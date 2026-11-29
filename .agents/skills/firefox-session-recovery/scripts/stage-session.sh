#!/bin/bash
# Put a session file where Firefox will load it at next start. Firefox MUST be closed.
# Usage: stage-session.sh PROFILE_DIR SESSION.jsonlz4 BACKUP_DIR
# Firefox's startup load order is: sessionstore.jsonlz4 (clean-shutdown file) FIRST, then
# sessionstore-backups/recovery.jsonlz4, recovery.baklz4, then previous.jsonlz4 and upgrade backups.
# Staging only recovery.jsonlz4 does NOT work after a clean quit, because the clean file wins.
# So we write the same file to all four. The files being replaced are saved in BACKUP_DIR first.
set -eu
P="${1:?profile dir}"; F="${2:?session file}"; B="${3:?backup dir (outside any cloud-synced folder)}"
[ -d "$P/sessionstore-backups" ] || { echo "not a Firefox profile: $P" >&2; exit 1; }
if [ -z "${STAGE_SKIP_PROCESS_CHECK:-}" ] && { pgrep -x firefox >/dev/null 2>&1 || pgrep -x Firefox >/dev/null 2>&1; }; then   # STAGE_SKIP_PROCESS_CHECK is for testing on a COPY only
  echo "Firefox is running. Quit it (Cmd/Ctrl+Q) and wait for it to exit, then re-run." >&2; exit 1; fi
if [ -f "$P/sessionCheckpoints.json" ] && ! grep -q 'sessionstore-final-state-write-complete' "$P/sessionCheckpoints.json"; then
  echo "WARNING: last run did not finish its final session write (crash or force-quit). Staging anyway is safe; your files are saved first." >&2; fi
sleep 3   # let the final write settle
mkdir -p "$B"; chmod 700 "$B"
stamp=$(date +%Y%m%d-%H%M%S); S="$B/replaced-by-stage-$stamp"; mkdir -p "$S"
for f in sessionstore.jsonlz4 sessionstore-backups/recovery.jsonlz4 sessionstore-backups/recovery.baklz4 sessionstore-backups/previous.jsonlz4; do
  [ -f "$P/$f" ] && cp -p "$P/$f" "$S/$(echo "$f" | tr / _)"; cp "$F" "$P/$f"; done
echo "staged $(basename "$F") into 4 files; replaced files saved in $S"
shasum -a 256 "$F" "$P/sessionstore.jsonlz4" "$P"/sessionstore-backups/{recovery.jsonlz4,recovery.baklz4,previous.jsonlz4} | cut -c1-16
