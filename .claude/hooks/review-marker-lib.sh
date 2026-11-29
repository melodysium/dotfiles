#!/bin/bash
# Shared by review-before-push.sh (checks markers) and the self-review skill's mark-reviewed (writes them).
#
# A marker is a file named by the FULL commit id, in REVIEW_STATE, holding "<verdict>\t<epoch>\t<hmac>".
# The id covers a commit's content, parents and description, so any later change makes a new id and the
# old marker simply stops matching. The HMAC key lives next to the markers (mode 600). This is a reminder
# for the agent, not access control: the same user can read the key, so see TaskNotes for stronger designs.

REVIEW_STATE="${CLAUDE_PUSH_REVIEW_DIR:-$HOME/.claude/state/push-review}"

review_sig() { # <commit> <verdict> <epoch>
  printf '%s|%s|%s' "$1" "$2" "$3" | openssl dgst -sha256 -hmac "$(cat "$REVIEW_STATE/.key")" -r | cut -d' ' -f1
}

review_marker_valid() { # <commit>
  local f="$REVIEW_STATE/$1" verdict epoch sig
  [ -f "$f" ] && [ -f "$REVIEW_STATE/.key" ] || return 1
  IFS=$'\t' read -r verdict epoch sig < "$f"
  [ "$verdict" = "Ship it" ] && [ -n "$sig" ] && [ "$sig" = "$(review_sig "$1" "$verdict" "$epoch")" ]
}
