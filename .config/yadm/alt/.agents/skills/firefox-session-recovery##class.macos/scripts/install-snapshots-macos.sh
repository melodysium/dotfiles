#!/bin/bash
# Install (or re-install) the periodic Firefox session snapshot job as a macOS LaunchAgent.
# Usage: install-snapshots-macos.sh [interval-seconds, default 1800]     Uninstall: install-snapshots-macos.sh --uninstall
# Snapshots go to ~/.firefox-backups/snapshots  (a dot folder in $HOME: NOT inside Documents/Desktop,
# which are often synced to OneDrive/iCloud/Dropbox, and snapshots contain your URLs and form data).
# Linux: run snapshot-session.sh from cron (*/30 * * * *) or a systemd user timer instead.
set -eu
LABEL=local.firefox-session-snapshots; PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"; UIDN=$(id -u)
if [ "${1:-}" = "--uninstall" ]; then launchctl bootout "gui/$UIDN/$LABEL" 2>/dev/null || true; rm -f "$PLIST"; echo "uninstalled (snapshots left in ~/.firefox-backups)"; exit 0; fi
INTERVAL="${1:-1800}"; BASE="$HOME/.firefox-backups"; BIN="$BASE/bin"
mkdir -p "$BIN" "$HOME/Library/LaunchAgents"; chmod 700 "$BASE"
cp "$(cd "$(dirname "$0")" && pwd)/snapshot-session.sh" "$BIN/snapshot-session.sh"; chmod 755 "$BIN/snapshot-session.sh"
cat > "$PLIST" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key><array><string>/bin/bash</string><string>$BIN/snapshot-session.sh</string></array>
  <key>StartInterval</key><integer>$INTERVAL</integer>
  <key>RunAtLoad</key><true/>
  <key>ProcessType</key><string>Background</string>
  <key>LowPriorityIO</key><true/>
  <key>StandardOutPath</key><string>$BASE/snapshot.log</string>
  <key>StandardErrorPath</key><string>$BASE/snapshot.err.log</string>
</dict></plist>
PL
launchctl bootout "gui/$UIDN/$LABEL" 2>/dev/null || true
launchctl bootstrap "gui/$UIDN" "$PLIST"
echo "installed $LABEL (every ${INTERVAL}s). Snapshots: $BASE/snapshots   Log: $BASE/snapshot.log"
