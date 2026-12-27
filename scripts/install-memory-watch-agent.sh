#!/usr/bin/env bash
# =============================================================================
# Install (or re-install) the launchd agent that starts the outside memory watcher from THIS Mac
# every hour (mezo-r36n9.485.45, runbook §Memory health). Run it once per machine, and again
# whenever memory-watch-dispatch.sh changes: the agent runs a COPY of it in
# ~/.local/share/mezo-memory-watch/, so it depends neither on where the repository lives nor on
# which branch a checkout is on (same shape as install-db-backup-agent.sh).
#
# Needs: `gh` signed in on this Mac with the right to run workflows of the repository.
#
# Usage: scripts/install-memory-watch-agent.sh [owner/repo]     (safe to re-run)
#        Default repository: the `origin` remote of this checkout.
# Remove: launchctl bootout gui/$(id -u)/com.mezo.memory-watch
#         rm ~/Library/LaunchAgents/com.mezo.memory-watch.plist
# =============================================================================
set -euo pipefail

LABEL="com.mezo.memory-watch"
HERE="$(cd "$(dirname "$0")" && pwd)"
INSTALL_DIR="$HOME/.local/share/mezo-memory-watch"
SCRIPT="$INSTALL_DIR/memory-watch-dispatch.sh"
TEMPLATE="$HERE/$LABEL.plist"
TARGET="$HOME/Library/LaunchAgents/$LABEL.plist"
DOMAIN="gui/$(id -u)"

REPO="${1:-$(git -C "$HERE" remote get-url origin | sed -E 's#^(git@github\.com:|https://github\.com/)##; s#\.git$##')}"
[[ "$REPO" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || { echo "FAIL: not an owner/repo name: $REPO"; exit 1; }

mkdir -p "$INSTALL_DIR"
install -m 755 "$HERE/memory-watch-dispatch.sh" "$SCRIPT"
case "$SCRIPT" in *'|'*|*'&'*|*'<'*|*'"'*) echo "FAIL: unsupported character in path: $SCRIPT"; exit 1 ;; esac

mkdir -p "$(dirname "$TARGET")"
sed -e "s|__DISPATCH_SCRIPT__|$SCRIPT|" -e "s|__REPO__|$REPO|" "$TEMPLATE" > "$TARGET"
plutil -lint "$TARGET" >/dev/null

launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
launchctl bootstrap "$DOMAIN" "$TARGET"
launchctl print "$DOMAIN/$LABEL" >/dev/null || { echo "FAIL: the agent did not load"; exit 1; }

echo "OK: $LABEL loaded, hourly at :37 -> $SCRIPT $REPO"
echo "    log: /tmp/$LABEL.log · run now: launchctl kickstart $DOMAIN/$LABEL"
