#!/bin/bash
# PreToolUse(Bash) hook: a reminder to run the `self-review` skill before pushing code.
# Denies `jj git push` / `git push` unless every commit about to be pushed has a valid review marker
# (see review-marker-lib.sh). It is a reflex, not access control, so anything it can't work out is allowed.
#
# Exempt a push on purpose (e.g. docs-only) by prefixing the command: CLAUDE_SKIP_PUSH_REVIEW='<reason>' jj git push ...
# Skips are logged to $REVIEW_STATE/skips.log; unexpected cases are logged to $REVIEW_STATE/hook.log.

input=$(cat)
cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty')
cwd=$(printf '%s' "$input" | jq -r '.cwd // empty')
[ -n "$cmd" ] || exit 0

# Match only real push commands: drop quoted strings first so a commit message that mentions "git push" doesn't count.
unquoted=$(printf '%s' "$cmd" | perl -0777 -pe "s/'[^']*'//g; s/\"(?:[^\"\\\\]|\\\\.)*\"//g")
printf '%s' "$unquoted" | grep -qE '(^|[;&|(]|[[:space:]])(jj[[:space:]]+git[[:space:]]+push|git[[:space:]]+push)([[:space:]]|$)' || exit 0
printf '%s' "$unquoted" | grep -qE '(^|[[:space:]])--dry-run([[:space:]]|$)' && exit 0

source "$HOME/.claude/hooks/review-marker-lib.sh" 2>/dev/null || exit 0
mkdir -p "$REVIEW_STATE" 2>/dev/null
log() { printf '%s %s\n' "$(date -u +%FT%TZ)" "$*" >> "$REVIEW_STATE/hook.log" 2>/dev/null; }
[ -d "$cwd" ] || cwd=$PWD

# A leading `cd <dir> &&` (or `;`) changes where the push runs; the hook's own cwd is the session's.
cd_target=$(printf '%s' "$cmd" | sed -nE "1s/^[[:space:]]*cd[[:space:]]+(\"([^\"]+)\"|'([^']+)'|([^[:space:]&;|]+))[[:space:]]*(&&|;).*/\2\3\4/p")
if [ -n "$cd_target" ]; then
  cd_target="${cd_target/#\~/$HOME}"
  case "$cd_target" in /*) ;; *) cd_target="$cwd/$cd_target" ;; esac
  [ -d "$cd_target" ] && cwd="$cd_target"
fi

# Explicit, logged opt-out.
if printf '%s' "$unquoted$cmd" | grep -q 'CLAUDE_SKIP_PUSH_REVIEW='; then
  reason=$(printf '%s' "$cmd" | sed -nE "s/.*CLAUDE_SKIP_PUSH_REVIEW=('([^']*)'|\"([^\"]*)\"|([^[:space:]]+)).*/\2\3\4/p" | head -n1)
  if [ -n "$reason" ]; then
    printf '%s\t%s\t%s\t%s\n' "$(date -u +%FT%TZ)" "$cwd" "$reason" "$cmd" >> "$REVIEW_STATE/skips.log" 2>/dev/null
    exit 0
  fi
fi

commits=""
if printf '%s' "$unquoted" | grep -qE 'jj[[:space:]]+git[[:space:]]+push'; then
  jjq() { jj --ignore-working-copy --color=never -R "$cwd" "$@" 2>/dev/null; }
  jjq root >/dev/null || { log "jj root failed in $cwd; allowing"; exit 0; }

  # jj prints the dry-run summary on stderr, so capture both streams here.
  push_args=$(printf '%s' "$unquoted" | sed -E 's/[0-9]*>>?&?[^[:space:]]*//g; s/.*jj[[:space:]]+git[[:space:]]+push//; s/(&&|\|\||[;|&]).*//' | tr -d '\n')
  dry=$(jj --ignore-working-copy --color=never -R "$cwd" git push --dry-run $push_args 2>&1)
  printf '%s' "$dry" | grep -qi 'nothing changed' && exit 0

  # Tips of what will be pushed, from the dry run's "bookmark: NAME [add to <id>]" / "[move ... from A to B]" lines
  # (the last id in the brackets is the new target; deletions have no new commit). Resolved to full ids below.
  for short in $(printf '%s' "$dry" | grep -E '^[[:space:]]*bookmark:' | grep -viE 'delete' | grep -oE '[0-9a-f]{8,}\]' | tr -d ']'); do
    full=$(jjq log -r "$short" --no-graph -T 'commit_id' | head -n1)
    [ -n "$full" ] && commits="$commits $full"
  done
else
  gitq() { git -C "$cwd" "$@" 2>/dev/null; }
  gitq rev-parse --git-dir >/dev/null || { log "not a git repo: $cwd; allowing"; exit 0; }
  args=$(printf '%s' "$unquoted" | sed -E 's/[0-9]*>>?&?[^[:space:]]*//g; s/.*git[[:space:]]+push//; s/(&&|\|\||[;|&]).*//')
  positional=()
  for w in $args; do case "$w" in -*) ;; *) positional+=("$w") ;; esac; done
  src="HEAD"
  if [ -n "${positional[1]:-}" ]; then src="${positional[1]%%:*}"; fi
  src="${src#+}"
  full=$(gitq rev-parse --verify -q "$src^{commit}")
  [ -n "$full" ] && commits="$full"
fi

[ -n "$commits" ] || { log "could not tell what '$cmd' pushes; allowing"; exit 0; }

missing=""
for c in $commits; do review_marker_valid "$c" || missing="$missing ${c:0:12}"; done
[ -n "$missing" ] || exit 0

msg="Self-review reminder: no recorded review for:${missing}. Run the \`self-review\` skill (read-only subagent review loop) on what you are about to push; on a 'Ship it' verdict it records the marker. If this push doesn't need review (docs-only, config-only), say why by prefixing the command with CLAUDE_SKIP_PUSH_REVIEW='<reason>' (logged). This hook is a reminder, not access control."
jq -n --arg r "$msg" '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:$r}}'
exit 0
