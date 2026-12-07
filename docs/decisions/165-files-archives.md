# 165 Files: archives, "Extract here" as yazi
Status: accepted (2026-12-07; built on files `archives`, live test pending) · Source: you (2026-12-07: "spectra-files should also support zip and other archives like yazi does") + inferred (where yazi leaves room: the task's progress, cancel, undo, servers, the password's path)

**Decision:** Files extracts archives the way yazi 26.9.1 does, with its built-in `extract` plugin and its default config; nothing yazi lacks is added except what Files' tasks already give every operation (progress, cancel, undo). No compressing.

**What yazi does (read in its source, 26.9.1: `yazi-config/preset/yazi-default.toml`, `yazi-plugin/preset/plugins/extract.lua`, `archive.lua`, `mime-local.lua`, `yazi-vfs/src/fns.rs`):**
- `[opener] extract = [{ run = "ya pub extract --list %s", desc = "Extract here" }]`; `[open] rules`: `application/{zip,rar,7z*,tar,gzip,xz,zstd,bzip*,lzma,compress,archive,cpio,arj,xar,ms-cab*}` → `["extract", "reveal"]`, so Enter extracts and `O` lists Extract here, Reveal. No key of its own, no `--to` (the plugin's second argument is only used for a tar inside), no compress.
- Each archive (`%s`: the selection) is its own task, "Extract <path>". 7-Zip (`7zz`, else `7z`): `x -aou -sccUTF-8 -p<pwd> -o<tmp>` into a hidden `.tmp_<hash>` folder in the archive's folder.
- `tidy`: nothing came out → an error; a single file that 7-Zip calls a tar (a `.tar.gz`'s) → extracted in turn and removed; else the target is the single item's name, or the archive's name less its archive extensions (`7z apk bz2 bzip2 cbr cbz exe gz gzip iso jar rar tar tgz xz zip zst`), made unique (`name_1.ext` for a file, `name.ext_1` for a folder), and the item (or the whole temp folder) is moved there.
- Encrypted (exit 2 and " Wrong password" on stderr): the only archive asks `Password for "<name>":` (obscured) and retries while wrong; Esc stops without an error; with several archives it fails: "'<path>' is password-protected, please extract it individually and enter the password". A failure after a partial extraction still tidies what came out, then reports the error.
- Done: the first archive's result is hovered if its folder is the current one (`track`).
- Mime types: its `mime-local` drops `x-` from the type and subtype and `vnd.` from the subtype before the rules see them.

**What Files does (built):** the same opener line and rules (Files runs `ya pub extract …` itself as a task; any other line runs as before), the same 7-Zip call and tidy, names, tar step, password retry, the several-archives error, the hover. On top, as every Files task: a task kind `extract` with progress (7-Zip's percentages), cancel (7-Zip's process group stopped, the temp folder removed), and undo (the result goes to the trash). Rules now read mime types as yazi names them (`x-` and `vnd.` dropped) and Files' by-name types for archives follow `file(1)` (`.rar` was `x-rar-compressed`, `.zst`, `.lzma`, `.cab`, `.tgz` had none): before this, `.7z`, `.tar`, `.rar`, `.xz`, `.bz2` never reached the extract rule. The old default opener (`7zz x -y %s`, unpacked over the archive's folder, overwriting) is gone.

**Differences from yazi (inferred, overrule):**
- The password goes to 7-Zip's prompt on its stdin, never `-p<pwd>` on the command line (yazi's shows in `ps` while 7-Zip runs); the first try uses `-p` (empty) as yazi, so nothing prompts.
- The password ask's second time says "Wrong password." (yazi asks again without a word).
- Esc on the password marks the task cancelled (yazi ends it as done, with nothing made).
- Cancelling removes the temp folder (yazi leaves `.tmp_…`).
- `u` trashes the result; on a server (GVfs' FUSE folder) it extracts the same way but can't be undone (no trash), as copies there.
- 7-Zip ships in the package's base set (`previewTools = false` keeps it), as it did for listings.

**Why:** yazi's keys and config are Files' contract (153); its extract is small and already does the right thing (no tar bombs, no overwrites).

**Flaws:**
- 7-Zip reads the password as one line: a password with a newline can't be given. It is kept in the service's memory as a plain string until the task ends (not zeroed).
- A task waiting for its password keeps the service running (it never stops with a task running); the window closed meanwhile leaves it waiting until cancelled from the task list.
- Progress is 7-Zip's percentage of the archive's size, not bytes written; a tar inside a `.tar.gz` starts again at 0.
- On a server 7-Zip reads and writes through GVfs' FUSE folder: slow for big archives.
- Types by name only (no `file(1)`): an archive with the wrong extension gets the opener its name says.
- A broken archive leaves what came out before the error (as yazi), under the target's name.

**Open:**
- Compressing: yazi has none built in (plugins such as ouch.yazi do); a "Compress" opener or command would be Files' own. Yours to decide.
- `iso`, `deb`, `rpm`, `apk`, AppImage and disk images: yazi previews them but its open rules don't extract them; Files does the same.
- Extract to another folder (yazi's plugin can, no opener uses it).
- Gallery pages FilesExtract, FilesExtractPassword, FilesExtractTask; live check `tools/files-live/archive.sh` (files).
