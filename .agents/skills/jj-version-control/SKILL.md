---
name: jj-version-control
description: How to do version control for Melody, who uses Jujutsu (jj) while teammates use git. Consult before any state-changing VCS command (commit, describe, new, squash, rebase, bookmark, push), when writing commit or branch names, when a repo may or may not be a jj repo, when jj reports divergent changes or refuses a push, or when briefing parallel subagents while history is being rewritten.
---

# Version control: jj (Jujutsu)

Melody uses Jujutsu for version control; her teammates use `git`. Commit and branch naming conventions (Jira ticket + Conventional Commits, small commits) are in her global instructions, not here. For workspaces and worktrees see `jj-worktree-handoff`.

## Which tool

- For any **state-changing** command, use `jj`, not `git`.
- For **read-only** commands, `jj` or `git` are both fine (prefer `jj --ignore-working-copy` for reads when you don't want jj to snapshot the working copy).
- If a repo isn't initialized for `jj` yet, pause and ask whether to initialize it.

## Rewrites change commit ids; change ids stay put

`jj describe`, `squash`, `rebase` and similar rewrite the target and **all its descendants**, giving them new commit ids. Learned 2026-11-09: describing several commits one after another by commit id (copied from an earlier `jj log`) rewrote the already-rewritten descendants, left several **divergent** changes, and made `jj git push` refuse ("no author and/or committer set" on a divergent commit).

- After any rewrite, address commits by **change id**, a bookmark, or `@-`, not by a commit id from before the rewrite.
- If you see `(divergent)`, list the copies (`jj log -r 'change_id(<id>)'`), compare content and description, then `jj abandon` the stale copies by their *commit* ids.

## Pushing

- Push a branch with `jj git push --bookmark <name>` (this jj version has no `--allow-new`; new bookmarks push directly with `--bookmark`). A plain `jj git push` refuses to create a new remote bookmark until it's tracked (`jj bookmark track <name>@origin`).
- Before pushing code, run the `self-review` skill; a hook blocks unreviewed pushes.
- Move the bookmark to the tip before pushing: `jj bookmark set <name> -r @` (or the change you want pushed).
- Branch new work from the trunk (`master`/`main`) rather than on top of unrelated unmerged commits: `jj new master`.

## Commit messages

A PostToolUse hook (`~/.claude/hooks/jj-coauthor-trailer.sh`) appends a `Co-Authored-By: Claude <model> <noreply@anthropic.com>` trailer to `jj commit`/`jj describe` messages that lack one. It reads the model from the session transcript (so it follows model switches) and falls back to a bare "Claude" if it can't. If a message already has a Claude trailer, the hook leaves it, even a stale one.

## Parallel subagents

While one agent is rewriting jj history or the working copy, parallel subagents can still help if they're **report-only** (no filesystem writes, not even temp files). Save their results yourself afterwards.
