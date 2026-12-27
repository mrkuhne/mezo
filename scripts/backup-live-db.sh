#!/usr/bin/env bash
# =============================================================================
# Offsite pull of the LIVE mezo Postgres onto the admin Mac (mezo-osj, ADR 0009).
#
# The on-cluster half is k8s/postgres/backup-cronjob.yaml (nightly pg_dump onto
# the postgres-backup PVC, 14-day rotation). This script is the OFFSITE half:
# it streams a fresh pg_dump over Tailscale into ~/MrKuhne/mezo-live-backups/
# (30-copy rotation) and also refreshes the sealed-secrets SEALING KEY export —
# the one secret a cluster rebuild cannot recreate (runbook §6).
#
# Scheduled by launchd: scripts/com.mezo.db-backup.plist (hourly at :15 with
# --if-missing-today, so it pulls once a day and retries hourly until it has;
# if the Mac was asleep at the scheduled time, launchd fires it on wake). The agent runs a COPY
# of this file outside the repo: after changing it, and on a new Mac, run
# scripts/install-db-backup-agent.sh. Run manually any time.
# =============================================================================
set -euo pipefail

export KUBECONFIG="${KUBECONFIG:-$HOME/.kube/mezo-k3s.yaml}"
DEST="${MEZO_BACKUP_DIR:-$HOME/MrKuhne/mezo-live-backups}"
KEEP=30
STAMP=$(date +%F-%H%M)

mkdir -p "$DEST"

# The launchd agent fires every hour with --if-missing-today: one verified dump a day, and a
# morning without network (Mac asleep, Tailscale down) is retried the next hour instead of the
# next day (mezo-b4s1y). Silent, so the log is not filled with 23 skip lines a day.
if [ "${1:-}" = "--if-missing-today" ] && ls "$DEST"/mezo-"$(date +%F)"-*.dump >/dev/null 2>&1; then
  exit 0
fi

echo "[$(date '+%F %T')] mezo live backup starting -> $DEST"

# 1. Fresh logical dump, custom format (pg_restore-able), streamed over Tailscale.
#
# A plain `kubectl exec ... > file` is NOT safe here: when the remote command exits, the stream
# is closed and whatever is still in transit is dropped, with exit code 0. Measured 2026-12-26
# (mezo-m3kd5): 2-7 MB missing from every 40 MB test transfer, and the 37 MB dump arrived
# 4 MB short, so pg_restore failed on it. So the pod also sends the SHA-256 of what it wrote (on stderr) and
# then waits on stdin; this side closes stdin only when the local file has that checksum.
fetch_verified() {  # $1 = command run in the pod, its stdout is the payload · $2 = destination
  local cmd="$1" out="$2" tmp want="" rc="" pid size last=-1 idle=0 ok=1
  tmp=$(mktemp -d); mkfifo "$tmp/ack"
  kubectl exec -i -n mezo postgres-0 -- sh -c \
    "{ $cmd; echo \"rc=\$?\" >&2; } | { tee /dev/fd/3 | sha256sum >&2; } 3>&1; read -r _ || true" \
    < "$tmp/ack" > "$out" 2> "$tmp/err" &
  pid=$!
  exec 9> "$tmp/ack"                      # holds the pod's stdin open
  while kill -0 "$pid" 2>/dev/null; do
    sleep 2
    want=$(grep -Eo '^[0-9a-f]{64}' "$tmp/err" | head -1 || true)   # empty while the pod still writes
    size=$(stat -f %z "$out")
    if [ "$size" != "$last" ]; then idle=0; last=$size; continue; fi
    [ -n "$want" ] && [ "$(shasum -a 256 "$out" | cut -d' ' -f1)" = "$want" ] && break
    idle=$((idle + 2))
    [ "$idle" -lt 300 ] || { kill "$pid" 2>/dev/null || true; break; }   # no byte for 5 minutes
  done
  exec 9>&-                               # release the pod
  wait "$pid" 2>/dev/null || true
  rc=$(grep -Eo '^rc=[0-9]+' "$tmp/err" | head -1 || true)
  if [ -n "$want" ] && [ "$rc" = "rc=0" ] && [ "$(shasum -a 256 "$out" | cut -d' ' -f1)" = "$want" ]; then
    ok=0
  else
    grep -Ev '^[0-9a-f]{64}|^rc=' "$tmp/err" | tail -5 >&2 || true
  fi
  rm -rf "$tmp"
  return $ok
}

PART="$DEST/mezo-${STAMP}.dump.part"
for attempt in 1 2 3; do
  if fetch_verified 'pg_dump -U mezo -Fc mezo' "$PART"; then break; fi
  echo "  attempt $attempt: the dump did not arrive whole"
  rm -f "$PART"
  [ "$attempt" -lt 3 ] || { echo "FAIL: no verified dump after 3 attempts"; exit 1; }
done
mv "$PART" "$DEST/mezo-${STAMP}.dump"
echo "  dump OK, checksum verified: mezo-${STAMP}.dump ($(du -h "$DEST/mezo-${STAMP}.dump" | cut -f1))"

# 2. Sealed-secrets sealing key — without it, the git-committed SealedSecrets are
#    undecryptable after a rebuild. PRIVATE FILE: stays on this Mac, never in git.
kubectl get secret -n kube-system -l sealedsecrets.bitnami.com/sealed-secrets-key -o yaml \
  > "$DEST/sealed-secrets-key.yaml.part"
mv "$DEST/sealed-secrets-key.yaml.part" "$DEST/sealed-secrets-key.yaml"
chmod 600 "$DEST/sealed-secrets-key.yaml"
echo "  sealing key refreshed"

# 3. Rotation: keep the newest $KEEP dumps.
ls -1t "$DEST"/mezo-*.dump 2>/dev/null | tail -n +$((KEEP + 1)) | while read -r old; do
  rm -f "$old"
  echo "  rotated out: $(basename "$old")"
done
rm -f "$DEST"/*.part

echo "[$(date '+%F %T')] done · $(ls "$DEST"/mezo-*.dump | wc -l | tr -d ' ') dumps on disk"
