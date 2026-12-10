---
name: manage-dotfiles-repo
description: Sort, commit, and push changes to Melody's yadm-managed dotfiles repo across its branches and remotes — triage modified and untracked files, commit each change on the right branch, rebase extension branches onto main, scan for private details, and push to the right remotes. Manual only; invoke as /manage-dotfiles-repo, or when Melody asks to commit, sync, or upstream her dotfiles.
disable-model-invocation: true
---

# Managing the dotfiles repo

Read this when Melody wants her dotfiles changes sorted, committed, and pushed. It is a **checkpointed workflow with her**, not an autonomous cleanup: triage and pushes are her calls.

## Ground rules

- **yadm is plain git here.** Use `yadm <git command>` for everything in this repo, including state-changing ones. This overrides the global "use `jj`" rule for this repo only (jj's commit-everything model doesn't suit a `$HOME` work tree; yadm's staged-on-request model does).
- **Never switch branches in `$HOME`.** The work tree *is* `$HOME`: checking out another branch deletes every file only the old branch tracks (shell config, scripts), breaking live shells and tools mid-session. Make commits on other branches with `scripts/commit-to-branch`, or in a scratch `git worktree` outside `$HOME`.
- **The public remote must never receive private details**: Melody's surname, her employer's internal names/hosts/URLs/ticket IDs, credentials. Section "Keep private details out" is mandatory before any push to it, and a `pre-push` hook enforces it mechanically (below). The same hook also enforces **commit identity** (below). Don't bypass it (`SKIP_LEAK_SCAN`, `SKIP_IDENTITY_CHECK`) without Melody's explicit say-so.
- **Push by explicit remote and branch.** Never `--all`, `--mirror`, `--tags`, or a multi-URL "push everywhere" remote (one such remote existed and was deleted: a single wrong push to it would have published the work branch publicly).
- **Back up before rewriting history**: `yadm tag backup/<yyyy-mm-dd>-<branch> <branch>` for each branch you will move. Local tags only; never push them. Delete once she's happy.
- **Check in rather than decide** on anything ambiguous: where a change belongs, whether something is private, whether to force-push.
- **The scripts are bash; the interactive shell is zsh, which doesn't word-split variables.** `G="git --git-dir=…"; $G log` fails there ("no such file or directory"), so write the command out or use a function. Then confirm a check really ran: an empty result from a broken command looks exactly like "clean".

## What to verify first (don't assume)

```bash
yadm status; yadm branch -vv; yadm remote -v
yadm fetch <remote>          # each remote by name; tracking refs go stale
yadm ls-remote --heads <remote>   # ground truth for what each remote has
```

- **Branches:** `main` is the shared base. Every other branch is an *extension* of main for one context (work, linux). Extension branches are kept as small as possible and rebased onto `main`. Per-device differences that are not private (macOS vs Linux, personal vs work devices) belong on `main` as **classes** (next section), not on a branch.
- **Remotes:** each remote receives `main` plus its own extension branch(es), nothing else. The public remote gets `main` and the generic extension branches (e.g. `linux`) only. Which branch and remote are which (names, URLs) is private: see `~/.agents/AGENTS.local.md`. If it's not there, ask Melody.
- **Config commands:** `yadm config` writes to yadm's own identity file (`~/.config/yadm/config`), which git hooks and plain `git` can't see. For real repo config (hooks path, remote flags) use **`yadm gitconfig`**.
- **Identity is per branch.** `main`, and anything that goes to a public remote, must be authored **and** committed as the public identity (`melodysium <melodysium@gmail.com>`). A work branch may use its own identity. Mechanism: the repo config (`~/.local/share/yadm/repo.git/config`) sets `user.*` to the public identity, plus `[includeIf "onbranch:<branch>"] path = <file>` for a branch that needs another one (the file sits beside the repo config and holds a `[user]` section; both are machine-local and untracked, and which branch uses whose identity is private: see `~/.agents/AGENTS.local.md`).
  - `yadm commit` on the **checked-out** branch picks the right identity up by itself.
  - Scratch worktrees (their branch is `tmp-<branch>`, which doesn't match `onbranch:`), `git --git-dir=…` plumbing and rebases do **not**: set it with `eval "$(scripts/branch-identity --env <branch>)"`, naming the real branch. `scripts/commit-to-branch` does this for you.
  - `~/.config/yadm/config` is **not** read by git or yadm when committing; don't rely on it for identity.
  - Check new commits with `git log --format='%h %an <%ae> / %cn <%ce>'`. A rebase keeps authors but rewrites the committer to whatever identity is set. `scripts/identity-check` and the pre-push hook enforce the rule.

## Where a change belongs

| Change | Goes to |
|---|---|
| Useful on any machine, nothing private | `main` |
| Only meaningful on some devices, nothing private (macOS-only, Linux-only, personal-device packages) | `main`, as a class alternate (see "Classes and alternates") |
| Only meaningful for one private context (work tooling, work skills) | that extension branch, as a **new file** |
| Mixed: a generic edit entangled with a private one | split it: generic part to `main`, private part to the extension branch |
| A tracked-on-main file that needs private content | **genericize it** on `main`, put the private part in a new file on the extension branch |
| Secrets, caches, history, installer-managed files, generated or borrowed files | the exclude list (below), never a branch |

- **Prefer new files over edits to shared files on extension branches.** Edits conflict on every rebase and tend to leak back. Give `main` a hook that loads an optional `*.local` file (see `bootstrap_local` in `.config/yadm/bootstrap-common`, and the `.zshrc.local` / `.gitconfig.local` pattern), then put context-specific content in that file on the extension branch.
- **Skills and docs on `main` are generic only.** Use "work ticket" and "wiki page", not product or employer names. Context-specific guidance goes in a skill that exists only on the extension branch, or in `~/.agents/AGENTS.local.md`.
- Home-directory dotfiles that tools create (`~/.zprofile`, `~/.zshrc`, …) while `ZDOTDIR` points elsewhere are a smell: the shell never reads them. De-duplicate against what's in `$ZDOTDIR`, then keep, adapt, or drop what remains.

## Workflow

## Classes and alternates

Each device sets its classes with `yadm config --add local.class <name>` (stored in the repo config, never pushed). yadm links the best-matching `file##class.<name>` to `file`; a class that is not set makes that variant inert (it is still checked out, just not linked).

| Class | Set on |
|---|---|
| `macos` | every Mac |
| `linux` | Linux devices (currently the VPS) |
| `personal` | graphical day-to-day devices (personal packages; work devices never have it) |

- **Prefer a portable base file with guards** (`command -v x`, `[[ -f ... ]]`) over alternates. Where a file mixes shared and OS-specific content, keep the shared part at its path and move the rest into an optional include that is a class alternate (`.zshrc` sources `.zshrc_macos` if it exists; jj's `configs/editors.toml##class.macos`).
- **Whole-file alternates** are for files that are entirely OS-specific, or that have two real variants (`bootstrap##class.macos` / `##class.linux`, `.claude/settings.json##class.*`). Editing the live file edits the variant through the symlink, so commits still work from `$HOME`. Claude Code writes through a symlinked `settings.json`; other tools that rewrite their own config (p10k, karabiner, iTerm) are untested, so watch for a real file replacing the link.
- **Skills** that must not load on some devices live in `~/.config/yadm/alt/.agents/skills/<name>##class.<c>`: a skills folder is scanned by directory, so an inert variant next to the link would still load.
- **Brewfile extras**: `Brewfile##class.macos` evaluates every `~/Brewfile.*`, so a class adds packages with `Brewfile.<name>##class.<name>` (e.g. `Brewfile.personal`), no code change.
- **Bootstrap**: `.config/yadm/bootstrap` is `bootstrap##class.macos` or `##class.linux`; shared steps (yadm hooks, `bootstrap.local`) live in `bootstrap-common`. Both must stay idempotent.
- Check which variant is live with `yadm list`/`ls -l`, and re-link after changing classes or adding variants with `yadm alt`.
- Zsh plugins are loaded by sheldon (`~/.config/sheldon/plugins.toml`), not brew or oh-my-zsh, so they are the same on every OS.

### 1. Preflight
Run the verification block above. Note which branch is checked out (the others can only be committed to via plumbing or a worktree) and whether any branch needs a rebase onto `main`.

### 2. Survey
```bash
yadm status                       # modified tracked files
yadm diff --stat                  # size of each change
~/.agents/skills/manage-dotfiles-repo/scripts/sweep-untracked   # open decisions among untracked files
```
`sweep-untracked` lists only dotfile-ish places and only what is neither tracked nor in the exclude list, so **its output is exactly the set that needs a decision**. Also look at untracked files *inside* tracked dirs: `yadm ls-files --others --exclude-standard -- <dir>`. Read each diff and each new file; don't triage from names.

### 3. Triage with Melody (checkpoint)
Present a table: each change → `main` / extension branch / exclude / drop, with a one-line reason, plus a recommendation for each ambiguous one. For a new script in `~/.local/bin`, check whether it is hand-written (commit) or installer-managed (exclude). Look for secrets before suggesting any commit (mask when printing). Wait for answers.

### 4. Commit to `main`
Commit **one atomic change per commit**, Conventional Commits style: `<type>: <summary>` (types per the global AGENTS.md; no ticket ID, dotfiles have none), plus the session's attribution trailer.

```bash
export DOTFILES_COMMIT_TRAILER='<attribution line from the session>'
scripts/commit-to-branch main "feat: add foo abbreviation" .config/zsh-abbr/user-abbreviations
```

- Splitting one file's changes into several commits: build each intermediate blob with `git apply --cached <patch>` on a throwaway `GIT_INDEX_FILE`, then pass `<path>=<blobsha>`. Verify that the final blob equals the work-tree file.
- Only commit the work tree's content to `main` when the file is identical on `main` and the checked-out branch at HEAD, otherwise you will commit the other branch's edits. Check with `yadm rev-parse main:<path> HEAD:<path>`.

### 5. Commit to the extension branch(es)
For each extension branch, in a scratch worktree outside `$HOME`:
```bash
git --git-dir=$HOME/.local/share/yadm/repo.git worktree add -b tmp-<branch> <scratch>/wt-<branch> <branch>
cd <scratch>/wt-<branch> && git rebase main     # skip a commit that duplicates one already on main
# copy files in from $HOME, then:  git add … && git commit …
```
- Set the **branch's** identity in the shell that runs `git rebase` / `git commit`: `eval "$(~/.agents/skills/manage-dotfiles-repo/scripts/branch-identity --env <branch>)"`. It is the public one for most branches, but not for one that has its own (see "Identity is per branch"), and git won't pick it up in the worktree. (The global ticket-prefix `prepare-commit-msg` hook doesn't run here: this repo has its own tracked hooks dir, see below.)
- A rebase conflict is information: read it. A commit duplicated across branches with different hashes usually conflicts; check whether main's copy is the intended one and `git rebase --skip`. (Once, an old unresolved conflict had been committed with `<<<<<<<` markers; grep the tree for markers after any rebase: `git grep -nE '^(<<<<<<<|>>>>>>>) ' HEAD`.)
- When done, move the branch and sync the index without touching the work tree. In `$HOME`, with the extension branch checked out: `yadm reset <tmp-branch tip>` (mixed). Then `yadm status` should show only what you *meant* to leave uncommitted. Remove the worktree: `git worktree remove` and `git branch -D tmp-<branch>`.
- If the work tree holds the **old** version of a file whose bad version you just replaced (like the marker case), restore it deliberately with `yadm checkout -- <file>` and tell Melody.

### 6. Keep private details out
Before any push to the public remote, run the scan on every branch it will receive:
```bash
scripts/leak-scan main <personal-branch>                  # full history: surfaces pre-existing leaks too
scripts/leak-scan --since <remote>/<branch> <branch>      # only what's about to be pushed
```
The patterns live in `~/.config/yadm/leak-patterns` (private; exists only on the work branch). If it's missing, ask Melody for the patterns; don't guess. Also confirm identities: `scripts/identity-check --public --branch <branch> -- <remote>/<branch>..<branch>` (or eyeball `git log --format='%h %an <%ae> / %cn <%ce>' <remote>/<branch>..<branch>`). Any hit blocks the push until Melody decides: fix going forward, or rewrite history (her call; it changes every hash after the leak).

### 7. Push (checkpoint)
The `pre-push` hook (`.config/yadm/git-hooks/pre-push`) re-runs `leak-scan` on exactly what is being sent, for any remote marked public, and fails closed if the patterns file is missing; for **every** remote it also runs `identity-check` on the commits being sent. It is the backstop for step 6, not a replacement: run the checks yourself first so problems surface before the push.
Show the plan first: remote, branch, old → new hash, and whether it is a force push. Rebased branches need Melody's standing form:
```bash
yadm push --force-with-lease --force-if-includes <remote> <branch>
```
`main` goes to every remote; each extension branch only to its own. Fast-forward pushes need no force flags. Afterwards `yadm ls-remote --heads <remote>` should show the new hashes.

### 8. Wrap up
Report what landed where (hashes, remotes), what's still uncommitted or undecided, and anything surprising. Mention the backup tags so she can delete them.

## Rewriting history (only with Melody's go-ahead)

For removing a leak that is already pushed, or fixing authorship. It changes every hash after the first touched commit and needs a force-push to every remote that has the branch. Never rewrite in `$HOME` or against a real remote first: do it in a scratch clone, verify, then move refs.

1. **Back up**: `yadm tag backup/<date>-<branch> <branch>` for each branch you will move (local only).
2. **Scratch clone**: `git clone --no-hardlinks file://$HOME/.local/share/yadm/repo.git <scratch>/rewrite`, then a local branch for each one you will rewrite (a clone checks out only one).
3. **Rewrite every affected branch in one `git filter-branch` call**, so they share the new commits (`FILTER_BRANCH_SQUELCH_WARNING=1`). Use `--index-filter` for content (swap the blob with `git update-index --cacheinfo`; there's no work tree to touch) or `--env-filter` for identity (dates are kept). Give it an explicit range such as `<main-tip>..<branch>` to leave the commits below untouched. A removed line still inside a later commit's diff just becomes a smaller diff there.
4. **Import under a holding namespace and verify before moving anything**: `yadm fetch <scratch>/rewrite '+refs/heads/<b>:refs/rewrite/<b>'`. Check that commit counts match; each changed commit's diff to its old self is only what you intended (`git diff --numstat old new`); tip trees are unchanged (or changed as intended); authors, committers, dates and subjects are equal unless identity was the point; `leak-scan` and `identity-check` pass on the new refs. Confirm each check really ran, using a positive control.
5. **Move refs with compare-and-swap**: `yadm update-ref refs/heads/<b> <new> <old>`. The checked-out branch needs nothing else if its tree is unchanged, otherwise a mixed `yadm reset`. Delete the `refs/rewrite/*` holding refs.
6. **Rebase extension branches onto the new `main`** (unless step 3 already covered them), re-run the checks, show the push plan, then force-push each branch to each remote that has it. GitHub keeps old commits reachable by SHA until it garbage-collects them; say so.
7. **Other clones**: a rewritten branch can't be pulled normally. On each other machine, fetch, then reset the branch to the remote's (only after saving any local commits, e.g. as a patch), or re-clone. Local commits made on the old history must be replayed onto the new one (`git cherry-pick`).

## The pre-push hook (identity and leak guard)

Shared in `main`, generic: `.config/yadm/git-hooks/pre-push` calls two scripts. Per-machine setup, done once (the bootstrap script does the hooks path and the public identity):

```bash
yadm gitconfig core.hooksPath ~/.config/yadm/git-hooks   # repo-local; overrides the global core.hooksPath
yadm gitconfig remote.<public-remote>.public true        # only remotes marked public are leak-scanned
yadm gitconfig user.name  <public name>                  # the public identity is this repo's default...
yadm gitconfig user.email <public email>                 # ...so a plain `yadm commit` never uses the global one
# only for a branch that needs its own identity (which one: ~/.agents/AGENTS.local.md); run AFTER the user.* keys:
yadm gitconfig 'includeIf.onbranch:<branch>.path' config-<branch>   # file beside the repo config, with a [user] section
```

Order matters: git reads the config top to bottom and the last value wins, so the `includeIf` section must come after `[user]`. Re-setting `user.*` later keeps its place, so re-running bootstrap is safe. Without this setup a fresh clone commits with the global identity, and only the pre-push check notices.

- **`scripts/identity-check`, every remote.** The commits being sent (author *and* committer) must use the identity their branch requires: `main`, and anything sent to a public remote, must be the public identity, which is written into the script, so **every clone enforces it, with no private file needed**; a branch the repo config maps to its own identity must use that one (commits already on `main` are excluded; they're checked when `main` is pushed); other branches have no rule. It *requires* the right identity, where `leak-scan` only *rejects* private patterns, so it also catches an identity that no pattern names.
- **`scripts/leak-scan`, public remotes only.** The private patterns come from `~/.config/yadm/leak-patterns` at run time (template: `.config/yadm/leak-patterns.example`).
- Remotes not marked public are never leak-scanned, so the work branch can go to the internal remote.
- When testing it, **never test against the real public remote.** Make a throwaway bare repo, add it as a remote, mark it public, and push there: a private-content push must be blocked and a clean one must pass.
- A hook that silently isn't running is the failure mode to rule out: this repo once had the hook linked into `repo.git/hooks/` while the global `core.hooksPath` pointed elsewhere, so it never ran, and keys set with `yadm config` weren't visible to it.

## Claude Code settings (`~/.claude/settings.json`) and hooks

- `main` holds a **portable, generic** `settings.json` and the scripts in `~/.claude/hooks/`. Anything employer-specific (internal MCP tool permissions, internal hostnames) lives only in the work branch's version of the same file: user-scope settings can't be layered across files, so the work branch carries a small edit to one shared file.
- **Portability rules** (documented behaviour): permission rules use `~/` for home-relative paths (`Edit(~/.claude/skills/**)`), never `//Users/<name>/...`; hook commands use shell form with `"$HOME"/...`; `env` values and `trustedDirectories`-style keys get no expansion (and `trustedDirectories` isn't a documented key).
- **Keep the employer-specific entries as one contiguous block** at the top of `permissions.allow`. Then the generic version is the live file minus that block, and the two branches' edits to the file don't overlap, so rebases stay clean. The same goes for any other array in the file (e.g. `permissions.additionalDirectories`: a work-only directory goes first). To build the generic blob, drop the work-only lines with `grep -vE '<work-only patterns>'` and confirm it still parses as JSON (`python3 -c 'import json,sys; json.load(open(sys.argv[1]))' <file>`).
- Claude Code appends new "always allow" approvals to the live file. Triage each new entry like any other change: generic goes to `main`, employer-specific goes in the work branch's block.
- Commit the generic version to `main` by building its blob (live file minus the block) and passing `path=blobsha` to `commit-to-branch`; then, after rebasing the work branch, commit the full live file there.

## The machine-local exclude list

**Path: `~/.local/share/yadm/repo.git/info/exclude`** (git's native per-repo ignore file: untracked, never pushed, read automatically; it is *not* `~/.config/yadm/exclude`, which git wouldn't read). Convention:

- An entry means "**reviewed, decided not to commit**", grouped under a comment that says why and when. Don't add things just to quiet the sweep; undecided items stay unlisted so `sweep-untracked` keeps showing them.
- Name installer-managed files in `~/.local/bin` individually. A wildcard would hide the new hand-written scripts the sweep exists to catch.
- It's lost with the machine, which is fine: rebuilding it is rerunning the sweep and re-deciding. Its header comment points back here.
- `yadm status` hides untracked files by default, so the exclude list only affects `sweep-untracked`, `ls-files --others`, and `git add` of a directory.

## Scripts

- `scripts/commit-to-branch <branch> "<subject>" <path | path=blobsha>...`: commit to a branch that isn't checked out, using a throwaway index. Uses the branch's identity (`branch-identity`); when that is the public one, it refuses if it matches a leak pattern.
- `scripts/branch-identity [--env | --strict | --public] <branch>`: print the identity a branch's commits must use (`--env`: shell exports for the `GIT_*` variables). The public identity unless the repo config maps the branch elsewhere.
- `scripts/identity-check [--public] --branch <name> -- <rev-list args>`: verify author and committer of a commit range against the branch's required identity. Run by the pre-push hook; also handy before a rebased push. It reads the yadm git-dir, so `HEAD` or a branch name means *that* repo's, not a scratch worktree's: pass SHAs when checking a worktree's commits.
- `scripts/leak-scan [--since <rev>] <ref>...`: scan file contents, paths, authors, messages, and diffs for private patterns.
- `scripts/sweep-untracked`: list untracked, un-excluded dotfile candidates. Edit `SWEEP_ROOTS` in it when a new tool starts keeping hand-written config somewhere new.
