---
name: firefox-session-recovery
description: Recover Firefox tabs after a restart or crash leaves a blank, 1-tab or stuck window (tab sidebar frozen on spinners, "all my tabs are gone"). Finds the last good session file, exports every tab to a plain list, gets Firefox to restore it, and bisects sessions that hang the restore. Also installs a periodic session backup. Works for any Firefox profile; includes optional Sidebery support. Manual only; invoke as /firefox-session-recovery when Firefox lost or can't restore your tabs.
disable-model-invocation: true
---

# Recovering Firefox tabs

Read this when Firefox opened to a blank or 1-tab window, or hangs on startup (window frame, no content, sidebar stuck loading), and you want your tabs back. It is a **checkpointed workflow with the user**: they quit and launch Firefox; you read, copy, analyse and stage files. Don't kill or relaunch Firefox yourself.

Your tabs are almost always still on disk. The failure is usually Firefox *rotating the good file away* on restart, or *hanging while restoring it*, not losing data.

Scripts live in `scripts/` (Python 3 standard library + bash). Run Python with `python3 -I` and give it **copies or read-only paths**, never edit a live profile's files while Firefox runs.

## Ground rules

1. **Copy before anything else, and before any quit.** Every Firefox start and quit rewrites session files; a restart can replace the good `previous.jsonlz4` with a 1-tab stub. Copy `sessionstore-backups/` and `sessionstore.jsonlz4` first.
2. **Back up outside cloud-synced folders.** A profile copy contains cookies and sometimes saved logins. `~/Documents` and `~/Desktop` are often synced (OneDrive, iCloud, Dropbox). Use a dot folder like `~/.firefox-backups/`, mode 700.
3. **Never click "Refresh Firefox"** (in the troubleshoot dialog or `about:support`). It rebuilds the profile.
4. **The user quits and launches.** After they quit, wait until the process is gone *and* `sessionCheckpoints.json` contains `sessionstore-final-state-write-complete`, then act. `stage-session.sh` refuses while Firefox is running.
5. **Keep the original file untouched.** Trials are modified copies. Every stage saves what it replaces.
6. **Tell the user what you could not verify.** Say so when a theory rests on one test.

## 1. Triage (read-only)

Profiles: macOS `~/Library/Application Support/Firefox/Profiles/`, Linux `~/.mozilla/firefox/` (also snap `~/snap/firefox/common/.mozilla/firefox/`, flatpak `~/.var/app/org.mozilla.firefox/.mozilla/firefox/`), Windows `%APPDATA%\Mozilla\Firefox\Profiles\`. The running profile is the one holding `.parentlock` / named in `ps` output (`-profile`); with no flag, check `profiles.ini` and `installs.ini`. A profile chooser window is not an open profile.

```bash
P="<profile dir>"
ls -laT "$P/sessionstore-backups"; cat "$P/sessionCheckpoints.json"
```

| What you see | Meaning |
|---|---|
| Checkpoints stop at `final-ui-startup`, never `sessionstore-windows-restored`; `recovery.jsonlz4` stops updating | **Hung restore.** Tabs may exist in the window but the session saver never started. Go to step 5 after steps 2–4. |
| Clean start, 1 tab, `previous.jsonlz4` / upgrade backups are big | **Rotated away.** Steps 2–4. |
| Window saved with `"busy": true` in the stub | Firefox died or hung mid-restore (matches upstream bug 2084751). |

## 2. Snapshot copies and inventory

```bash
B=~/.firefox-backups/incident-$(date +%F); mkdir -p "$B"; chmod 700 ~/.firefox-backups
cp -Rp "$P/sessionstore-backups" "$B/"; cp -p "$P/sessionstore.jsonlz4" "$B/" 2>/dev/null
python3 -I scripts/inventory.py "$P" ~/.firefox-backups/snapshots   # second argument optional
```

`inventory.py PROFILE [SNAPSHOT_DIR]` decodes every candidate and prints tabs, last-update time and `busy`. Pick the **newest** file with a healthy tab count. Candidates, best first: `previous.jsonlz4`, `upgrade.jsonlz4-*` (one per Firefox upgrade), periodic snapshots (step 7), `recovery.*`.

## 3. Export everything (the safety net)

Do this before anything risky.

```bash
python3 -I scripts/sidebery_panels.py "$P" > panels.json      # only if the Sidebery add-on is used
python3 -I scripts/export_tabs.py SESSION.jsonlz4 OUTDIR [--panel-names panels.json]
```

Writes `tabs.md` (readable tree), `tabs.json` and `tabs-bookmarks.html` (importable via Bookmarks > Manage Bookmarks > Import). Importing syncs if Firefox Sync is on, and the files contain sign-in URLs with auth parameters. Ask before importing, and don't share them.

## 4. Restore

Firefox's startup load order is **`sessionstore.jsonlz4` (the clean-shutdown file) first**, then `recovery.jsonlz4`, `recovery.baklz4`, then `previous.jsonlz4` and upgrade backups. After a successful load the clean file is renamed to `previous.jsonlz4` (source: `SessionFile.sys.mjs`, `loadOrder`). So **staging only `recovery.jsonlz4` silently fails after a clean quit**; stage all four.

1. Ask the user to quit Firefox (⌘Q / Ctrl+Q) and say when it's closed. Never force-kill.
2. Optional but recommended: full copy of the profile (`cp -Rp "$P" ...`, ~1 GB) while it is closed.
3. `scripts/stage-session.sh "$P" SESSION.jsonlz4 "$B"` writes the file into all four locations and saves the replaced ones.
4. Ask the user to launch Firefox normally (pick the right profile in the chooser).
5. Verify: `sessionCheckpoints.json` now has `sessionstore-windows-restored`, and `inventory.py "$P"` shows `recovery.jsonlz4` fresh with the full tab count and `busy [False]`. Slow page loading afterwards is normal (tabs load lazily).

If it restored, copy the live `recovery.jsonlz4` to `$B` immediately, then do step 7. If it hangs again, go to step 5. Each quit writes a new stub; just restage.

## 5. If the restore hangs

Work in this order. Each round is quit, stage, launch (~1 minute); the original stays untouched.

1. **Change the selected tab.** `make_trial.py IN OUT --selected first-unpinned` (add `--strip-selected-formdata` to also drop saved form data / typed text from the old selected tab). In the incident that produced this skill, the full 457-tab session hung (also in safe mode), while the same file with *only* the selected-tab index changed restored fully. The selected tab was an `about:newtab` page holding saved form data and typed URL-bar text. Try this first: it is one field, and keeps everything. It was one A/B result, so treat it as likely rather than proven.
2. **Bisect by tab range.** `make_trial.py IN OUT --keep 0:P,P:mid` (P = number of pinned tabs, always kept) then the other half. Both halves fine but the whole file hangs: count or size. One half hangs: halve it again until one tab; then drop that tab and re-add its URL from the export.
3. **Rule out extensions.** Safe mode: macOS hold **Option (⌥)** while launching (Shift is Windows/Linux), or `open -a Firefox --args -safe-mode`. A profile chooser may appear first; the "Open Firefox in Troubleshoot Mode?" dialog comes after you pick the profile. Choose **Open**, never Refresh. If it hangs identically in safe mode, extensions are not the cause.
4. **Last resort:** import `tabs-bookmarks.html` into a working profile.

## 6. Pitfalls seen in practice

- A hung restore leaves a **1-tab stub** in `recovery.jsonlz4` and `sessionstore.jsonlz4`: the saver never ran, so don't mistake it for your tabs.
- **Sidebery** (tree-style sidebar): tree data (`id`, `panelId`, `parentId`) is stored per tab in the session file, panel names in the add-on's IndexedDB, group names in the group tab URLs. It rebuilds the tree on a good restore (ids renumbered; check shape, not ids). A sidebar full of spinners with a tab count badge during a hang is not Sidebery's fault; confirm with safe mode.
- A tab that was **selected** at shutdown is loaded eagerly, as are pinned tabs; the rest are lazy (`browser.sessionstore.restore_on_demand`).
- Slow or flaky network around the incident (router outage, hotspot) can coincide with the hang; the incident above hung identically on a good connection.

## 7. Prevention: periodic snapshots

```bash
scripts/install-snapshots-macos.sh           # every 30 min, LaunchAgent; --uninstall to remove
```

Writes to `~/.firefox-backups/snapshots/<profile>/<timestamp>/`, skips unchanged state, hard-links unchanged files, keeps the newest 48 plus the *largest* snapshot of each of the last 14 days (so a day's stub never displaces its real session). Linux: run `scripts/snapshot-session.sh` from cron (`*/30 * * * *`) or a systemd user timer. Windows: Task Scheduler with the Python tools; the bash scripts need WSL or Git Bash. Don't assume it is running: check `launchctl print gui/$(id -u)/local.firefox-session-snapshots` and `~/.firefox-backups/snapshot.log`. Recover from a snapshot with `inventory.py "$P" ~/.firefox-backups/snapshots/<profile>`.

## Scripts

| Script | Purpose |
|---|---|
| `mozlz4.py` | decode / encode `.jsonlz4` / `.baklz4` (pure Python) |
| `inventory.py` | list every session file with tab counts, last update, `busy` |
| `export_tabs.py` | tabs to Markdown / JSON / importable bookmarks; keeps Sidebery tree |
| `sidebery_panels.py` | Sidebery panel id to name map from its IndexedDB |
| `make_trial.py` | modified copy: change selected tab, keep tab ranges, strip form data |
| `stage-session.sh` | write a session into the four load locations (Firefox closed) |
| `snapshot-session.sh`, `install-snapshots-macos.sh` | periodic snapshots and their LaunchAgent |

## Upstream

No Mozilla bug found (checked 2026-11-12) describing this exact hang. Closest: [bug 1650250](https://bugzilla.mozilla.org/show_bug.cgi?id=1650250) (slow startup with `about:newtab` as the active tab) and [bug 2084751](https://bugzilla.mozilla.org/show_bug.cgi?id=2084751) (restore never finishes, window saved `busy: true`). Search Bugzilla's Firefox / Session Restore component before filing. A useful report includes: the `sessionCheckpoints.json` content, `busy` flags, whether safe mode hangs, and the minimal change that fixed it.
