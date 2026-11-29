#!/bin/bash
# PostToolUse(Bash): append a `Co-Authored-By: Claude <model> <noreply@anthropic.com>` trailer to the
# message of a commit made with `jj commit` / `jj describe`, unless it already has a Claude trailer.
# The model name comes from the session transcript (the newest main-session assistant entry's
# `message.model`), so it follows /model switches. If it can't be read, the trailer says just "Claude"
# rather than guessing a version.
#
# Future: this trailer is a stopgap for recording which model/agent wrote a change. Melody is evaluating
# Atomic (a VCS with built-in agent provenance: model, tokens, cost per turn) as a possible home for that
# metadata instead. Nothing is adopted yet; see the TaskNote "Evaluate Atomic VCS (vs jj and git)"
# in her local-work vault before changing or replacing this hook, and don't run Atomic inside
# jj-colocated checkouts.
input=$(cat)
success=$(printf '%s' "$input" | jq -r '.tool_response.success // true')
cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty')
transcript=$(printf '%s' "$input" | jq -r '.transcript_path // empty')

[ "$success" = "true" ] || exit 0
printf '%s' "$cmd" | grep -qE '(^|[;&|]|[[:space:]])jj[[:space:]]+(commit|describe)([[:space:]]|$)' || exit 0

rev='@'
printf '%s' "$cmd" | grep -qE '(^|[;&|]|[[:space:]])jj[[:space:]]+commit([[:space:]]|$)' && rev='@-'

desc=$(jj log -r "$rev" -T 'description' --no-graph --color=never 2>/dev/null)
[ -n "$desc" ] || exit 0
printf '%s' "$desc" | grep -q 'Co-Authored-By: Claude' && exit 0

# claude-sonnet-5-5 -> "Claude Sonnet 5.5"; claude-3-5-sonnet-20241022 -> "Claude Sonnet 3.5".
# Family = the non-numeric words; version = the numeric parts joined with dots; 8-digit dates dropped.
model_label() {
  local id=$1 word family='' version=''
  id=${id#claude-}
  id=${id%%\[*}
  for word in ${id//-/ }; do
    case $word in
      [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]) ;;
      *[!0-9]*) family="$family$(printf ' %s' "${word:0:1}" | tr '[:lower:]' '[:upper:]')${word:1}" ;;
      *) version="${version:+$version.}$word" ;;
    esac
  done
  printf 'Claude%s%s' "$family" "${version:+ $version}"
}

model=''
if [ -n "$transcript" ] && [ -r "$transcript" ]; then
  model=$(tail -n 300 "$transcript" 2>/dev/null \
    | jq -r 'select(.type == "assistant" and (.isSidechain | not)) | .message.model // empty' 2>/dev/null \
    | grep '^claude-' | tail -n 1)
fi
label='Claude'
[ -z "$model" ] || label=$(model_label "$model")

newdesc=$(printf '%s\n\nCo-Authored-By: %s <noreply@anthropic.com>' "$desc" "$label")
jj describe -r "$rev" -m "$newdesc" >/dev/null 2>&1
