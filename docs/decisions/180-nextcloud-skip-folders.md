# 180 Nextcloud: skip subfolders from the app (choose what to sync), not in config
Status: done (accepted you, 2026-12-12: "1a"; looks CF1, SR1, FM1, NS1): service and window (nextcloud `nc-skip`), Files' part (files `nc-skip`), merged 2026-12-13 · Source: you (2026-12-12, below) + inferred (marked)

**Asked (you, 2026-12-12):** "our nextcloud sync is missing subfolder exclusions like the orig one had, i for example would like to never sync a specific folder in the pictures one"; "i dont want that in my dotfiles though, i would like it imperative"; "yes mockups first".

**Decision (inferred unless marked):**
- **Imperative (you):** a folder pair's skipped subfolders are set from the app (window, Files, CLI) and kept in the app's state (`<state>/spectra/nextcloud/state.json`, next to the skipped files), never written to config. Config `skip` (174, `[[sync.folders]] skip`) stays and is merged in: those show locked ("Set in nextcloud.toml"), and the UI can't un-skip them.
- **Service:** `skip_folder` / `unskip_folder` with `folder` (the pair's id) and `path` (relative to the pair's remote, `Raw` or `2025/Trips`) → `done`; the folder's state gains `skipped_folders: [{path, source: "config"|"app"}]`. Both go into the pair's `--unsyncedfolders` list, as config `skip` and the skipped files do today. `subfolders` gains `sizes` (PROPFIND `oc:size`, a folder's whole size on the server; inferred that the call is cheap enough per level) so the chooser and the un-skip confirmation can say "downloads 4.2 GB".
- **Un-skipping** downloads the folder again on the next run (a confirmation with the size). **Skipping keeps the local copy** by default; the confirmation offers "and move the local copy to the trash" (open, below: whether the engine lets us keep it in place).
- **CLI:** `spectra-nextcloud skip|unskip <folder> <path>`; today these take a file (174), so they take a folder too (a server folder → `skip_folder`, else `skip_file`; inferred). `status` lists skipped folders with their source.
- **Looks:** board `docs/designs/mockups/NextcloudSkip.dc.html`, to pick: **CF** where you choose (CF1 a "Choose folders" sheet with a checkbox tree over the Folders page, recommended; CF2 an inline tree under the folder row; CF3 first-level switches + "Show subfolders"); **SR** how a pair shows them after (SR1 one line "2 folders not synced" that opens the chooser, recommended; SR2 the list like skipped files, with Sync again); **FM** in Files (FM1 "Don't sync this folder" in the Nextcloud ▸ submenu, recommended; FM2 at the menu's top level) and how a skipped folder's local copy looks (NS1 a "not synced" badge, recommended; NS2 a dimmed row).

**Why:** the official client has "Choose what to sync" and you used it; keeping the choice in state matches 174's "Sync this folder…" (runtime additions in state, config as the declarative base). One selective-sync list per pair already exists, so this is mostly UI and two messages.

**Flaws:**
- **The local copy goes (checked, nextcloud-client 35 `src/libsync/discovery.cpp` `processBlacklisted`):** a newly skipped folder's files that the journal knows and that are unchanged (same mtime and size; folders always) are REMOVED locally on the next run; only files changed or created here since stay, ignored. This already holds for config `skip` today. So "keep" cannot be a plain skip: the service would have to move the folder aside before the run, and moving it back later re-deletes it while the journal still holds its records (inferred). Proving a real keep needs one vm-sync run before building.
- Un-skipping a folder whose copy was kept: nextcloudcmd has no journal entries for it, so files are matched by size and date and any that differ become conflict copies (inferred).
- Two lists of skips (config and state) for one pair; a config skip can't be overridden from the UI (by design, but a locked row can confuse).
- A folder renamed or moved on the server drops out of the skip list silently (paths, not file ids) and syncs again.
- Sizes come from one PROPFIND per level; big trees or slow servers make the chooser wait (shown as "…").
- The CLI's `skip`/`unskip` now mean file or folder by what the server has: a name that is both (impossible on one server) aside, a typo silently skips nothing (answer `not_found`).

**Open:**
- (picked: CF1, SR1, FM1, NS1)
- Keep vs trash: decided (you, 2026-12-12): the local copy goes to the trash; no "keep". Built as hard links into one trash entry before the run (moving the folder first would delete it on the server at un-skip, nextcloud-client 35 discovery.cpp); files kept by nextcloudcmd are unlinked again. OK'd by you ("go", 2026-12-12).
- Skipping a folder that has unsynced local changes: block, warn ("3 files only here"), or upload first?
- Local-only folders (never on the server): out of scope (that's `exclude`), or the same "Don't sync this folder"?
- Whether "Sync this folder…" from Places (NP1) should open the chooser right after adding a pair.
