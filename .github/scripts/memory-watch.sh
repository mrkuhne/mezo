#!/usr/bin/env bash
# Atlas 5.1 (mezo-r36n9.485.16): the watcher OUTSIDE the cluster for the memory health check.
#
# On 2026-10-21 every memory embedding started to fail and nobody noticed for three weeks. The server now checks its
# own memory hourly (MemoryHealthService) — but a notifier that lives inside the thing it watches goes down with it,
# and the cluster's own alert manager delivers nowhere. So this script asks the server from GitHub's side and turns a
# bad answer into ONE deduplicated `memory-health` issue, which GitHub's watch settings turn into a notification; the
# next good answer closes it, so recovery is as loud as breakage. Same shape as deploy-alert.sh.
#
# What counts as bad: the server does not answer (also: the whole cluster is down), the newest check is older than
# three hours (the hourly job stopped), or the check is RED. YELLOW is quality drift: the morning report shows it.
#
# THE REPOSITORY IS PUBLIC. This script prints and posts signal keys only: the answer's keys are matched against
# ^[a-z_]+$ before they go anywhere, and nothing else of the body is ever echoed.
#
# Env: REPO, STATUS_URL, MEMORY_HEALTH_TOKEN; DRY_RUN=1|true|yes prints instead of acting;
#      SIMULATE=green|red|stale|unreachable skips the call and ALWAYS prints only: an invented verdict must never
#      open or close a real issue (a local trial with DRY_RUN=true did exactly that on 2026-12-26).
set -uo pipefail

readonly ALERT_LABEL="memory-health"
readonly STALE_AFTER_SECONDS=$((3 * 3600))
readonly REMIND_AFTER_SECONDS=$((6 * 3600))   # the watcher runs hourly; an open alert is repeated at most this often

# key -> what it means, in the owner's language (no jargon; the runbook has the technical side)
meaning() {
  case "$1" in
    embed_canary)        echo "a próbahívás kétszer egymás után nem kapott választ az emlékeket kereshetővé tevő szolgáltatástól" ;;
    embed_errors)        echo "az új emlékek kereshetővé tétele sorozatban elbukik" ;;
    vectors_missing)     echo "van emlék, amely több mint két órája nem kereshető jelentés szerint" ;;
    writes_lost)         echo "egy beszélgetésből vagy napi összefoglalóból nem lett emlék" ;;
    jobs_dead)           echo "egy háttérfeladat végleg elakadt" ;;
    background_silent)   echo "az éjszakai rendszerezés két éjjel óta nem futott" ;;
    generation_mismatch) echo "a kereső más beállítással fut, mint amire a küszöböket mértük" ;;
    *)                   echo "$1" ;;
  esac
}

# Prints "<verdict>|<comma separated keys or detail>"; verdict: ok | red | stale | unreachable
read_status() {
  case "${SIMULATE:-}" in
    green)       echo "ok|"; return ;;
    red)         echo "red|embed_canary,vectors_missing"; return ;;
    stale)       echo "stale|"; return ;;
    unreachable) echo "unreachable|503"; return ;;
  esac
  : "${STATUS_URL:?STATUS_URL required}"
  : "${MEMORY_HEALTH_TOKEN:?MEMORY_HEALTH_TOKEN required}"
  local body code attempt
  body=$(mktemp)
  for attempt in 1 2 3; do
    code=$(curl -sS -m 20 -o "$body" -w '%{http_code}' \
      -H "X-Memory-Health-Token: ${MEMORY_HEALTH_TOKEN}" "$STATUS_URL" 2>/dev/null) || code="000"
    [ "$code" = "200" ] && break
    [ "$attempt" -lt 3 ] && sleep 30   # a deploy restarts the one replica; do not alert on that
  done
  if [ "$code" != "200" ]; then
    echo "unreachable|${code}"; rm -f "$body"; return
  fi
  local status checked age keys
  status=$(jq -r '.status // ""' "$body" 2>/dev/null)
  # Epoch seconds by jq, not `date -d` (GNU only): the same answer on the runner and on a Mac. Unparsable => 0 => stale.
  checked=$(jq -r '(.checkedAt // "" | sub("\\.[0-9]+"; "") | sub("\\+00:00$"; "Z") | fromdateiso8601?) // 0' "$body" 2>/dev/null)
  keys=$(jq -r '.red[]?' "$body" 2>/dev/null | grep -E '^[a-z_]{1,40}$' | paste -sd, -)
  rm -f "$body"
  case "$checked" in ''|*[!0-9]*) checked=0 ;; esac
  age=$(( $(date -u +%s) - checked ))
  if [ "$status" = "red" ]; then echo "red|${keys}"
  elif [ "$age" -gt "$STALE_AFTER_SECONDS" ]; then echo "stale|"
  elif [ "$status" = "green" ] || [ "$status" = "yellow" ]; then echo "ok|"
  else echo "unreachable|body"
  fi
}

alert_title() {
  case "$1" in
    red)         echo "Atlas memória: hiba (${2})" ;;
    stale)       echo "Atlas memória: a figyelő több mint három órája nem futott" ;;
    *)           echo "Atlas memória: a szerver nem válaszol a figyelőnek" ;;
  esac
}

alert_body() {
  local verdict="$1" detail="$2" key
  echo "**A memória-figyelő bajt jelez.**"
  echo
  case "$verdict" in
    red)
      echo "Ami nem működik:"
      for key in ${detail//,/ }; do echo "- \`${key}\`: $(meaning "$key")"; done
      ;;
    stale) echo "A szerver válaszol, de az óránkénti ellenőrzés több mint három órája nem futott le." ;;
    *)     echo "A szerver nem adott érvényes választ (kód: \`${detail}\`). Lehet, hogy az egész szerver áll." ;;
  esac
  echo
  echo "Neked nincs teendőd ezzel a bejegyzéssel: a következő Claude-munkamenet első dolga ez lesz"
  echo "(\`docs/infrastructure/runbook.md\`, „Memory health”). Amikor helyreáll, a bejegyzés magától lezárul."
  echo
  echo "_Nyitotta: \`.github/scripts/memory-watch.sh\` (mezo-r36n9.485.16). Személyes adat itt soha nem szerepel._"
}

main() {
  : "${REPO:?REPO=owner/name required}"
  local dry=0 result verdict detail existing
  case "${DRY_RUN:-0}" in 1|true|TRUE|yes) dry=1 ;; esac
  [ -n "${SIMULATE:-}" ] && dry=1
  result=$(read_status)
  verdict="${result%%|*}"; detail="${result#*|}"
  echo "memory health: ${verdict}${detail:+ (${detail})}"

  run_or_echo() { if [ "$dry" = "1" ]; then echo "DRY-RUN: $*"; else "$@"; fi; }
  # A failed list call is NOT "no open alert": acting on it would open a second issue or skip a close.
  if ! existing=$(gh issue list -R "$REPO" --label "$ALERT_LABEL" --state open --json number -q '.[].number' 2>/dev/null); then
    echo "could not list the alert issues — nothing opened or closed; the next run decides."
    return 1
  fi
  existing=$(echo "$existing" | grep -E '^[0-9]+$' || true)

  if [ "$verdict" = "ok" ]; then
    local number
    for number in $existing; do
      echo "recovered — closing alert issue #${number}."
      run_or_echo gh issue close "$number" -R "$REPO" --comment "Helyreállt: a memória-figyelő újra rendben találta."
    done
    return 0
  fi

  if [ -n "$existing" ]; then
    existing=$(echo "$existing" | head -1)
    # Unreadable or unparsable => 0 => "long ago" => remind: a doubt must never silence an alert.
    local touched
    touched=$(gh issue view "$existing" -R "$REPO" --json updatedAt \
      -q '(.updatedAt | sub("\\.[0-9]+"; "") | fromdateiso8601?) // 0' 2>/dev/null || echo 0)
    case "$touched" in ''|*[!0-9]*) touched=0 ;; esac
    if [ $(( $(date -u +%s) - touched )) -lt "$REMIND_AFTER_SECONDS" ]; then
      echo "alert issue #${existing} is already open and was updated less than six hours ago — no new comment."
    else
      echo "alert issue #${existing} is already open — commenting instead of opening a second one."
      run_or_echo gh issue comment "$existing" -R "$REPO" --body "$(alert_body "$verdict" "$detail")"
    fi
  else
    run_or_echo gh label create "$ALERT_LABEL" -R "$REPO" -c d73a4a -d "The memory health check is red (memory-watch.sh)" 2>/dev/null || true
    run_or_echo gh issue create -R "$REPO" --title "$(alert_title "$verdict" "$detail")" --label "$ALERT_LABEL" \
      --body "$(alert_body "$verdict" "$detail")"
  fi
  # Non-zero so the watching run is RED too: a green run reporting a red memory would be a second silent gate.
  return 1
}

if [ "${BASH_SOURCE[0]}" = "${0}" ]; then main "$@"; fi
