#!/usr/bin/env bash
# =============================================================================
# Starts the outside memory watcher (.github/workflows/memory-watch.yml) from the admin Mac
# (mezo-r36n9.485.45).
#
# Why: the watcher must run OUTSIDE the cluster, and GitHub's own scheduler does not start this
# repository's schedules reliably. The hourly `memory-watch` cron did not fire once in its first
# eleven hours (2026-12-27), and the weekly `ghcr-retention` starts 5 to 15 hours late. So this
# Mac asks GitHub to run the workflow every hour; the workflow's cron stays as the second line
# for the days this Mac is off.
#
# It only DISPATCHES: the check itself still runs on GitHub, so an alert issue is opened by the
# workflow's bot (GitHub does not notify the owner about issues his own account opens) and the
# health token never has to live on this machine.
#
# Scheduled by launchd: scripts/com.mezo.memory-watch.plist (hourly at :37; a slot missed while
# the Mac slept runs on wake). The agent runs a COPY of this file outside the repo: after
# changing it, and on a new Mac, run scripts/install-memory-watch-agent.sh.
#
# Usage: memory-watch-dispatch.sh <owner/repo>
# Env:   MIN_GAP_SECONDS (default 3000): skip when any run of the workflow started more recently,
#        so a working GitHub schedule or a manual run is not doubled.
#        DRY_RUN=1|true|yes prints instead of dispatching.
# =============================================================================
set -uo pipefail

# launchd starts with a bare PATH; gh lives in one of these. Appended, so a caller's PATH still wins.
export PATH="$PATH:/usr/local/bin:/opt/homebrew/bin:$HOME/.local/bin"

readonly WORKFLOW="memory-watch.yml"
readonly REPO="${1:?usage: memory-watch-dispatch.sh <owner/repo>}"
readonly MIN_GAP_SECONDS="${MIN_GAP_SECONDS:-3000}"

log() { echo "[$(date '+%F %T')] $*"; }

# Epoch seconds of the newest run, whatever started it. Empty: no run yet. A failed call is NOT
# "no run": without the list we cannot tell, and the next hour asks again.
if ! last=$(gh run list --repo "$REPO" --workflow "$WORKFLOW" --limit 1 \
      --json createdAt -q '.[0].createdAt | fromdateiso8601' 2>/dev/null); then
  log "could not list the runs of $WORKFLOW (network or gh sign-in): nothing dispatched"
  exit 1
fi

now=$(date +%s)
if [[ "$last" =~ ^[0-9]+$ ]] && [ $((now - last)) -lt "$MIN_GAP_SECONDS" ]; then
  exit 0   # silent: 23 of these a day on a day GitHub's schedule works
fi

case "${DRY_RUN:-}" in
  1|true|yes) log "DRY_RUN: would dispatch $WORKFLOW on $REPO"; exit 0 ;;
esac

# dry_run=false on purpose: the workflow's manual default is a rehearsal that prints only.
if gh workflow run "$WORKFLOW" --repo "$REPO" --ref main -f dry_run=false >/dev/null 2>&1; then
  log "dispatched $WORKFLOW (last run: ${last:-none})"
else
  log "dispatch of $WORKFLOW failed (network or gh sign-in)"
  exit 1
fi
