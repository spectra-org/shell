# 158 Files: the file chooser, round 2 (a dialog that does not need modes)
Status: proposed · Source: you (2026-12-04, after "Save image as…" from the browser: "that is not good yet, needs way more work on the portal functionality front"; gaps.md Later "files: the file chooser portal, round 2") + inferred (the list below, the variants, the keys)

Extends 153 (the FileChooser portal, phase 1), 155 (PL3 Places), 156 (MS1 toolbar). Mockup `docs/designs/mockups/FilesPicker.dc.html` (PS1–PS3 save, PO1–PO2 open; each with keys, mouse, a new folder, a typed path, the type switch and a 640 px window). A private copy: https://claude.ai/artifact/YRVrJZSzgjLz2YnCyV22dF (convenience only).

**What is wrong today (checked in files v0.1.1: `manager/pick.rs`, `portal/options.rs`, `FilesPickBar.qml`, `FilesView.qml`):**
- **Saving is modal.** "Save as:" is an input overlay that takes every key; to look elsewhere you Esc it, browse, then Ctrl+Enter (or the Save button) reopens it **with the app's name again: what you typed is lost** (`pick_cmd` → `ask_save_name(spec.name)`). GTK and KDE keep the name field and the folder on screen together.
- **Typed paths:** `~/…` is not expanded; `new/x.png` into a missing folder is handed to the app (its write then fails); `new/` saves a *file* named `new`; no completion.
- **New folder, then save into it:** possible (MS1's New, `a name/`) only by leaving the field, creating, entering, Ctrl+Enter.
- **Type and extension are not linked:** `F` only filters the listing; the name keeps `.png` when you switch to JPEG, a typed `.webp` does not switch the type. The type is a chip that cycles on click; you cannot see the list.
- **No recent files** (GTK's Open starts on Recent); **the last folder is one for every app, in memory**, gone when the service stops (30 s after its last client); **the picker's size is not remembered** and it opens at the full app size.
- **Open, several files:** the count is only the status pill; the foot and the Open button do not say "3"; a wrong type gives a notice only. No thumbnails in rows (153 phase 2, open).
- **`current_file`** (Save As of an existing file): its folder and name are used, the file is not shown as the one you will replace. **`modal` and `parent_window`** are read and ignored (Quickshell 0.3.2: no xdg-foreign, 153): the picker can fall behind its app.
- **SaveFiles** shows "Choose a folder to save in" without the files' names; a folder pick's default button says "Open" (GTK: "Select").
- **Present and fine:** the crumbs and MS1's back, forward, up, Places popup and New; PL3 Places (`g p`); Save and Cancel buttons; filters applied to the listing; `choices` (chips, `C`, sent back); `multiple`, `directory`, `accept_label`, `current_folder`, `current_name`; the replace confirm; the preview column (open); double click chooses; hidden files (`.`); search (`s`, `S`, `z`).

**Decision (as proposed):**
- **No modes in a save pick:** the name field is always on screen (where: PS1–PS3) and has the focus at the start. Two focus places, the name and the list: Tab and Shift+Tab move between them, a click puts the focus where you click, Ctrl+L goes to the name. In the name every key types; **in the list yazi's keys run as in the app.** Enter in the name saves into the folder the list shows; Enter in the list enters a folder, or on a file copies its name into the field (another Enter asks to replace). The field keeps what you typed through every move.
- **Paths in the name:** `~/…`, `/…` and `sub/name` work; while typing a `/` the list follows to that folder and the rest is completed inline (ghost text, Right or End takes it). A folder that does not exist: "Create folder ‘new’ and save there?" (inferred; GTK refuses, KDE creates). A trailing `/` goes into the folder, never saves a file.
- **New folder in place:** a button beside the crumbs (MS1's New) and Ctrl+Shift+N (GTK's key), `a name/` in the list: makes it, goes into it, the name field keeps its text.
- **Type and extension in sync** (KDE's "automatic extension", inferred): the type is a dropdown (a list with each type's patterns; `F` cycles in the list, Alt+T opens it from the name); choosing a type replaces the name's extension with the type's first glob when the old one belonged to another type; typing an extension that only one type matches switches to it. Mime-only types leave the name alone.
- **Recent and Places in the picker:** a "Recent" place (freedesktop `recently-used.xbel`, read only) first in the Places popup and in PL3; open picks with no `current_folder` and no remembered folder start there (inferred).
- **The last folder per app** (`app_id`; the portal's app id, empty for host apps: then the app's window class from the parent handle when known, else shared), kept in the state dir (`picks.json`), with the window size per kind (open, save). `[picker] remember = "app" | "shared" | "off"`, default `"app"`.
- **Open, several files:** the foot lists the selection ("3 selected: lighthouse.jpg, beach-sunset.jpg +1", a click shows them all), the button counts ("Open 3"), files of another type are dimmed and cannot be selected (the type filter shows them only when "All files" is chosen).
- **`current_file`:** the list opens with that file under the cursor, marked "will be replaced". **SaveFiles:** the foot lists the files; the existing ones are marked in the list. **A folder pick's button says "Select"** unless the app names it.
- **Keys where yazi and a dialog disagree** (the rest of yazi stays):
  - Letters: in a dialog they type; here they type only in the name field, in the list they are yazi's (`d` trash, `r` rename, `a` create work in the picker, with their confirms, as GTK's dialog can rename and delete).
  - **Esc:** yazi's `escape` first (visual mode, selection, find, filter); when there is nothing to escape it cancels the pick, from both places. `q` and Ctrl+C cancel. (Today's Esc-leaves-the-field goes away with the modes.)
  - **Tab:** yazi's spot; in a picker it moves the focus between the name and the list (spot: Open, below).
  - **Ctrl+S:** yazi's "cancel search"; in a picker it saves (Esc already cancels a search).
  - **Ctrl+Enter** stays (save/choose from anywhere); **Alt+Up** and **Backspace in the list** go up (GTK, KDE); **Ctrl+H** toggles hidden files besides `.`; **Ctrl+L** focuses the name (save) or opens `g Space`'s path field (open).
- **The look: one of PS1–PS3 for saving, PO1–PO2 for opening** (mockup):
  - **PS1 name docked at the foot** (KDE's and Windows' layout): FM1 with MS1's header unchanged, the foot is one row: Name field, Type dropdown, the app's choices, Cancel, Save. The eye ends where the button is; least change to FM1.
  - **PS2 name at the top** (GTK 4 / Nautilus' save dialog): a name row above the crumbs ("Name ___ in ~ / Pictures ›"), the columns below, the foot only choices and buttons. What GTK apps look like; one more header row.
  - **PS3 compact dialog** (860 × 560 by default): name at the top, one folder column with a narrow Places/Recent side list, no parent or preview column; a button grows it into the full three columns (remembered).
  - **PO1 full window** (FM1, three columns, the preview column as the preview pane), the selection tray and "Open 3" in the foot, the type dropdown.
  - **PO2 compact dialog** (as PS3): Places/Recent side list, one column, a preview pane at the right for the hovered file (images, text), off below 760 px; typing in the list goes to yazi's filter (`f`).

**Recommendation (inferred):** **PS1 + PO1.** They keep FM1 and MS1 exactly (you rejected the Nautilus-like FR3, 155) and only change the foot, which already holds Save, Cancel, the type and the choices; the name sits next to the button that uses it. The picker opens smaller than the app (1000 × 640 by default, remembered). PS2 if you want GTK's top field; PS3/PO2 later as `[picker] size = "compact"` only if the full window feels too big.

**Why:** the save flow failed because the name and the browsing were two modes; every dialog people know keeps both on screen. The rest (paths, new folder, type sync, recent, remembered folder) is what GTK and KDE users reach for in the first minute.

**Flaws:** two focus places in a keyboard-first app: a letter does two different things depending on where the focus is (the field's ring and the list's cursor colour must make it obvious); Ctrl+S, Tab and Esc now differ between the app and its picker; creating folders from a typed path is one confirm away from a typo'd folder; extension sync can rewrite a name you meant (only when the old extension belonged to another type); "Recent" reads a file GTK apps write, so Qt and terminal opens are missing; still not modal to the asking app.

**Open:**
- Your pick: PS1–PS3, PO1–PO2.
- Spot (yazi's Tab) in a picker: drop it (the preview column shows the same facts) or move it to `i` (inferred: drop).
- A typed missing folder: ask and create (proposed) or refuse like GTK.
- `[picker] remember` default `"app"` (proposed) vs `"shared"`.
- Thumbnails in rows (153 phase 2) before or after this round.
