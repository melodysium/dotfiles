#!/bin/bash
# Periodic snapshot of Firefox session files, so a bad restart can never cost you your tabs.
# Read-only on the profile. Run by launchd/cron/systemd (see install-snapshots-macos.sh); safe to run by hand.
# Env: FIREFOX_SNAPSHOT_DIR (default ~/.firefox-backups/snapshots), KEEP_RECENT (48), KEEP_DAYS (14).
# Retention: newest KEEP_RECENT snapshots, plus the LARGEST snapshot of each of the last KEEP_DAYS days
# (largest, so a day's one-tab stub after a bad restart never displaces its real session).
set -u
umask 077
DEST="${FIREFOX_SNAPSHOT_DIR:-$HOME/.firefox-backups/snapshots}"
KEEP_RECENT="${KEEP_RECENT:-48}"; KEEP_DAYS="${KEEP_DAYS:-14}"
case "$(uname)" in
  Darwin) ROOTS=("$HOME/Library/Application Support/Firefox/Profiles");;
  *)      ROOTS=("$HOME/.mozilla/firefox" "$HOME/snap/firefox/common/.mozilla/firefox" "$HOME/.var/app/org.mozilla.firefox/.mozilla/firefox");;
esac
fsize() { stat -f %z "$1" 2>/dev/null || stat -c %s "$1" 2>/dev/null || echo 0; }
FILES="sessionstore.jsonlz4 sessionstore-backups/recovery.jsonlz4 sessionstore-backups/recovery.baklz4 sessionstore-backups/previous.jsonlz4"
mkdir -p "$DEST" && chmod 700 "$DEST"
for root in "${ROOTS[@]}"; do
  [ -d "$root" ] || continue
  for p in "$root"/*/; do
    p="${p%/}"; [ -f "$p/sessionstore-backups/recovery.jsonlz4" ] || [ -f "$p/sessionstore.jsonlz4" ] || [ -f "$p/sessionstore-backups/previous.jsonlz4" ] || continue
    name=$(basename "$p"); snaps="$DEST/$name"; mkdir -p "$snaps"
    sig=$(for f in $FILES; do [ -f "$p/$f" ] && shasum -a 256 "$p/$f"; done | awk '{print $1}' | shasum -a 256 | awk '{print $1}')
    newest=$(ls -1 "$snaps" 2>/dev/null | grep -E '^[0-9]{8}-[0-9]{6}$' | sort | tail -n 1)
    [ -n "$newest" ] && [ "$(cat "$snaps/$newest/.sig" 2>/dev/null)" = "$sig" ] && continue      # unchanged
    ts=$(date +%Y%m%d-%H%M%S); tmp="$snaps/.tmp-$ts"; rm -rf "$tmp"; mkdir -p "$tmp"
    for f in $FILES; do
      [ -f "$p/$f" ] || continue; flat=$(basename "$f")
      if [ -n "$newest" ] && [ -f "$snaps/$newest/$flat" ] && cmp -s "$p/$f" "$snaps/$newest/$flat"; then ln "$snaps/$newest/$flat" "$tmp/$flat"   # unchanged file: hard link, no extra space
      else cp -p "$p/$f" "$tmp/$flat"; fi
    done
    echo "$sig" > "$tmp/.sig"; mv "$tmp" "$snaps/$ts"
    echo "$(date '+%F %T') snapshot $name/$ts recovery=$(fsize "$snaps/$ts/recovery.jsonlz4")B"
    # --- prune (only our own timestamped dirs under $snaps) ---
    names=$(ls -1 "$snaps" | grep -E '^[0-9]{8}-[0-9]{6}$' | sort)
    recent=$(echo "$names" | tail -n "$KEEP_RECENT")
    daily=$(for n in $names; do echo "$n $(fsize "$snaps/$n/recovery.jsonlz4")"; done \
      | awk '{d=substr($1,1,8); if ($2>=m[d]) {m[d]=$2; b[d]=$1}} END {for (d in b) print d, b[d]}' | sort | tail -n "$KEEP_DAYS" | awk '{print $2}')
    keep=$(printf '%s\n%s\n' "$recent" "$daily")
    for n in $names; do echo "$keep" | grep -qx "$n" || rm -rf -- "${snaps:?}/$n"; done
  done
done
exit 0
