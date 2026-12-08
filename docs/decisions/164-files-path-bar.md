# 164 Files: an editable path bar, and pasting into every input
Status: accepted (2026-12-07, you: "go build what you said"); built on files `path-bar`, live test by you pending · Source: you (2026-12-07: "spectra-files is missing a path input where i can copy a full path into"; "g space interactive doesnt allow for pasting a path into it though. go build what you said"; after the first build: "no its not done yet, it doesnt support ctrl+a") + inferred (the click, the keys, the formats and everything below). No mockup round (you: build it); gallery pages FilesPathBar, FilesPathBarNarrow, FilesCdPaste. Extends 156 (MS1's header) and 153 (yazi's keys).

**Decision:** the header's crumbs turn into a text field (the folder's full path, all selected) on Ctrl+L, a click on the folder's own crumb or on the space beside the crumbs, or ⋯ → Go to location; Enter goes there, Esc / a click elsewhere / focus lost give the crumbs back, Tab completes folder names from the service. One parser in the service reads what people paste, for the bar and yazi's `g <Space>` alike. Every input line takes the clipboard.

**The paste bug (you):** the input line is Files' own vi editor drawn as a label, not a Qt text field: no key pasted the clipboard (Ctrl+V and Shift+Insert were bound nowhere, so the key engine dropped them), yazi's `p` pasted only the editor's own register, and the field took only left clicks. Fixed for every input (rename, create, filter, find, search, shell, cd, Connect to server, the bar): Ctrl+V, Ctrl+Shift+V and Shift+Insert (Files' own `[input]` keys) paste the clipboard at the caret, a middle click the primary selection; yazi's `y` / `d` / `c` copy to the clipboard and `p` / `P` paste it, as yazi's do (never from a password). Line breaks become spaces (a trailing one is dropped).

**Inputs as desktop fields (you: "it doesnt support ctrl+a"; the details inferred):** every input keeps yazi's vi model and adds a desktop field's selection: Ctrl+A selects all; Shift+Left/Right/Home/End and Ctrl+Shift+Left/Right (by word) extend it; a drag while inserting makes it, a double click selects a word, a triple click all; typing or a paste replaces it, Backspace / Delete / Ctrl+Backspace / Ctrl+Delete delete it, Ctrl+C copies and Ctrl+X cuts it (never a password's). Ctrl+Left/Right move by word (yazi's keys; while inserting Ctrl+Right now lands after the word), Ctrl+Z undoes, Ctrl+Shift+Z and Ctrl+Y redo (yazi's input undo). **Changed from yazi 26.9.1's `[input]`:** Ctrl+A (yazi: line start; Home and `0` still are) and Ctrl+C (yazi: cancel; it still cancels when nothing is selected). **Added, unbound in yazi:** Ctrl+V, Ctrl+Shift+V, Shift+Insert, Tab, Ctrl+X, Ctrl+Z, Ctrl+Shift+Z, Ctrl+Y, Shift+Left/Right/Home/End, Ctrl+Shift+Left/Right. In normal mode a drag stays vi's visual selection.

**The bar (inferred):**
- The click: a parent crumb still navigates; the folder's own crumb (it did nothing before) and the empty space after the crumbs open the field (an I-beam pointer there). No edit icon (one more button in a full header); no double click (its first click would navigate).
- Ctrl+L (`goto`): free in yazi's defaults (every layer); GTK's and browsers' key, so it works in the picker window too.
- The field takes the room from the Places button to the tools (the server chip, crumbs and Empty trash hide), also below 880 px. On a server it shows the address (`sftp://me@nas/srv`); in Places and the trash it opens empty.
- It is an input ask with `origin = "bar"` drawn in the header: Up recalls earlier ones, Ctrl+U clears, the vi keys work; Esc closes at once (no normal mode in a location field).
- Tab: the subfolders of the typed folder starting with the last part (its own case first, else any case; hidden ones only after a `.`), cycling on further Tabs; also on a mounted server's address.

**What it takes (inferred):** a folder; a file (its folder, the file hovered); `~`, `~/…`, a path relative to the folder; `file://` URLs (percent-decoded, `localhost` allowed, another host refused); one pair of single or double quotes; blank space and line breaks around it (the first line of several); server addresses (`sftp`, `ssh`, `smb`, `dav`, `davs`, `ftp`, `ftps`, `sftp+sudo`, `sudo`) as Connect to server (`g n`), or straight to the folder while that server is mounted; anything else (`https://`) is refused. A path that is not there: "Not found: …" in the status line, the bar open again with the text. `g <Space>` takes the same, Tab included.

**Why:** a location you copied (a terminal, a browser's download list, a chat) should be one paste away; yazi's `g <Space>` is that prompt but could not be pasted into.

**Flaws:**
- The middle click relies on Qt pasting the primary selection into a hidden TextInput: tested on X11 (Xvfb) only; on Wayland it needs the compositor's primary selection (Hyprland has it), untested live.
- A failed path flickers: the bar closes and the service opens it again with the text.
- Tab lists the folder on the service's thread; a very slow server folder stalls the service for that long.
- Backslash-escaped spaces (`My\ Files`, as shells print them) are not unescaped.
- Error messages go through the notice under the list, not next to the field.
- yazi's input `y` now overwrites the clipboard, as yazi's does; a vi user who used `d` only to delete loses what was on it.
- A vi user who relied on Ctrl+A for the line start gets select-all (Home and `0` remain); a drag while inserting no longer enters vi visual mode, so `d` there types a d over the selection.
- The pre-existing live checks looked for a window named "Files" (renamed "Spectra Files" in files v0.2.0) and could not have found it; fixed on the same branch.

**Open:**
- A completion list under the field (the cd prompt's look) instead of cycling.
- Whether the field should also take a search (`?query`) or a bare host (`nas`) as `g n` does.
- An edit icon for touch (156's MS4 milestone).
