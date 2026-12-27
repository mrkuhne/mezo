#!/usr/bin/env bash
# =============================================================================
# Install (or re-install) the launchd agent for the daily offsite DB pull on THIS
# Mac (ADR 0009, runbook §6). Run it once per machine, and again whenever
# backup-live-db.sh changes: the agent runs a COPY of it in ~/.local/share/mezo-backup/,
# so it depends neither on where the repository lives nor on which branch a
# checkout is on.
#
# Why a script: the agent was set up by hand on the first admin Mac with a
# hardcoded checkout path. The next Mac never got it, and the offsite copy
# silently stopped for four months (mezo-m3kd5).
#
# Usage: scripts/install-db-backup-agent.sh        (safe to re-run)
# =============================================================================
set -euo pipefail

LABEL="com.mezo.db-backup"
HERE="$(cd "$(dirname "$0")" && pwd)"
INSTALL_DIR="$HOME/.local/share/mezo-backup"
SCRIPT="$INSTALL_DIR/backup-live-db.sh"
TEMPLATE="$HERE/$LABEL.plist"
TARGET="$HOME/Library/LaunchAgents/$LABEL.plist"
DOMAIN="gui/$(id -u)"

mkdir -p "$INSTALL_DIR"
install -m 755 "$HERE/backup-live-db.sh" "$SCRIPT"
case "$SCRIPT" in *'|'*|*'&'*|*'<'*|*'"'*) echo "FAIL: unsupported character in path: $SCRIPT"; exit 1 ;; esac

mkdir -p "$(dirname "$TARGET")"
sed "s|__BACKUP_SCRIPT__|$SCRIPT|" "$TEMPLATE" > "$TARGET"
plutil -lint "$TARGET" >/dev/null

launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
launchctl bootstrap "$DOMAIN" "$TARGET"
launchctl print "$DOMAIN/$LABEL" >/dev/null || { echo "FAIL: the agent did not load"; exit 1; }

echo "OK: $LABEL loaded, hourly at :15 until today's dump exists -> $SCRIPT"
echo "    log: /tmp/$LABEL.log · run now: launchctl kickstart $DOMAIN/$LABEL"
