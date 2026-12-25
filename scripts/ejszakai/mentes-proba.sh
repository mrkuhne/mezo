#!/usr/bin/env bash
# Restore rehearsal for the offsite DB dump (runbook §6): load the newest dump into a throwaway,
# network-less Postgres container, check it, remove the container. Never touches production.
# Prints counts only, never row content. Usage: mentes-proba.sh  (MEZO_BACKUP_DIR overrides the folder)
set -euo pipefail

DIR="${MEZO_BACKUP_DIR:-$HOME/MrKuhne/mezo-live-backups}"
IMAGE="pgvector/pgvector:pg16"      # same image as k8s/postgres
MAX_AGE_H=48
NAME="mezo-mentes-proba-$$"
LAST="$DIR/.mentes-proba-last"      # total row count of the last good rehearsal

fail() { echo "FAIL: $*"; exit 1; }

DUMP=$(ls -1t "$DIR"/mezo-*.dump 2>/dev/null | head -1 || true)
[ -n "$DUMP" ] || fail "no dump in $DIR"
[ -s "$DUMP" ] || fail "the newest dump is empty: $(basename "$DUMP")"
[ -n "$(find "$DUMP" -mmin -$((MAX_AGE_H * 60)))" ] || fail "the newest dump is older than ${MAX_AGE_H} h: $(basename "$DUMP")"
docker info >/dev/null 2>&1 || fail "Docker is not running"

trap 'docker rm -fv "$NAME" >/dev/null 2>&1 || true' EXIT
docker run -d --name "$NAME" --network none -e POSTGRES_USER=mezo -e POSTGRES_DB=mezo \
  -e POSTGRES_HOST_AUTH_METHOD=trust "$IMAGE" >/dev/null

# The image starts a temporary socket-only server first, so wait on TCP: only the real one listens there.
for i in $(seq 60); do
  docker exec "$NAME" pg_isready -q -h 127.0.0.1 -U mezo -d mezo && break
  [ "$i" -lt 60 ] || fail "the test database did not start"
  sleep 1
done

docker exec -i "$NAME" pg_restore -U mezo -d mezo --no-owner --no-privileges --exit-on-error < "$DUMP" \
  || fail "pg_restore stopped on $(basename "$DUMP")"

q() { docker exec -i "$NAME" psql -U mezo -d mezo -v ON_ERROR_STOP=1 -Atc "$1"; }
count() { q "select count(*) from $1"; }

EXPECTED=$(docker exec -i "$NAME" pg_restore -l < "$DUMP" | grep -c ' TABLE DATA ' || true)
TABLES=$(q "select count(*) from pg_tables where schemaname not in ('pg_catalog','information_schema')")
[ "$EXPECTED" -gt 0 ] || fail "the dump holds no table data"
[ "$TABLES" -ge "$EXPECTED" ] || fail "only $TABLES of $EXPECTED tables came back"
for t in app_user databasechangelog; do
  n=$(count "$t") || fail "table $t is missing"
  [ "$n" -gt 0 ] || fail "table $t is empty"
done

ROWS=$(q "select coalesce(sum((xpath('/row/c/text()', query_to_xml(format('select count(*) as c from %I.%I', schemaname, tablename), false, true, '')))[1]::text::bigint),0)
          from pg_tables where schemaname not in ('pg_catalog','information_schema')")
PREV=$(cat "$LAST" 2>/dev/null || echo 0)
if [ "$PREV" -gt 0 ] && [ $((ROWS * 100)) -lt $((PREV * 80)) ]; then
  fail "rows dropped by more than 20 %: $PREV -> $ROWS (a clean-up, or lost data?)"
fi
echo "$ROWS" > "$LAST"
echo "OK: $(basename "$DUMP") restored, $TABLES tables, $ROWS rows (previous rehearsal: $PREV)"
