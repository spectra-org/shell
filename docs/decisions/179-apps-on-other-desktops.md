# 179 The apps on another desktop: Files with what runs there, the desktop's colours
Status: done (accepted you, 2026-12-12: "go"; Files with the official client (files `desktop-apps`), phones through kdeconnectd (files `kde-phones`, connect `kde-lib`), the desktop colours (kit `desktop-colours`; the shell keeps Spectra's), merged 2026-12-13) · Source: you (2026-12-11/12: a friend on KDE Plasma with Nix and home-manager and the official Nextcloud client; "id like the files app to at least show the status and actions like nautilus just does without me having to set that up or dolphin", "optionally … use my custom ui built connect and sync things instead of the official ones, but it should be entirely optional"; "all of the apps that are extra could if possible also follow the colors of the according desktop") + inferred (marked)

**Decision:**
- **Files talks to the sync and phone backends the desktop already runs. Spectra's own apps are optional and take over when they are running.** Files picks one provider per feature at runtime:
  - **Sync:** Spectra's nextcloud service if it answers on its socket (everything built in 174). Otherwise the official Nextcloud desktop client's socket API (`$XDG_RUNTIME_DIR/<client name>/socket`, the one Dolphin's and Nautilus' plugins use). Through it Files gets the badges (`RETRIEVE_FILE_STATUS` / `RETRIEVE_FOLDER_STATUS`: OK, SYNC, NEW, ERROR, IGNORE and the `+SWM` shared flag, pushed `STATUS` updates, the roots from `REGISTER_PATH`), a header chip with the folder's status, and the client's own menu (`GET_MENU_ITEMS` → share, copy and open link, activity, versions, resolve conflict, make available locally) as Files' "Nextcloud ▸". Actions open the client's own dialogs.
  - **Phones:** the spectra-connect service if it answers. Otherwise kdeconnectd on the session bus directly: phones in Places, Send to phone, the phone's storage. This goes through a library crate in the connect repo (its kdeconnectd adapter, like `nextcloud-core`), never a second copy (inferred).
  - Neither present: nothing shows, as now.
- **Every app follows the desktop's colours when there is no Spectra theme** (kit `Theme`, so Files, nextcloud, connect, music, calendar, home and vault get it at once). The order is:
  1. Spectra's theme.json.
  2. The desktop's colours: on KDE, the whole colour scheme (Qt's palette from the Plasma platform theme, live; roles mapped onto the kit's colour roles). Elsewhere, the portal's `org.freedesktop.appearance` `color-scheme` and `accent-color` (GNOME and KDE), applied to the built-in scheme's dark or light variant. (inferred)
  3. The built-in Catppuccin Macchiato.
  - Per app `[theme] source = "auto" | "spectra" | "desktop" | "builtin"`, default `auto` (inferred).
- **Install:** each app keeps its own flake input and home-manager module. Files' docs get a "Files on another desktop" page (Plasma: `programs.spectra.files.enable`, nothing else needed; Spectra's nextcloud or connect as optional extras). Files' flake gets a check that its module evaluates and the service starts without the shell (inferred).

**Why:** a new user keeps the sync client and phone app their desktop set up, and Files still shows status and actions the way Dolphin and Nautilus do. Spectra's nicer UIs become an opt-in, not a requirement.

**Flaws:**
- The client's socket API is not a published, stable API. Its own plugins have used it for years and it has a version handshake (`VERSION:`). A client change could break Files quietly; a fake client in the tests pins what Files expects.
- In the default mode the menu wording and dialogs are the official client's (its look, not ours). Files' conflict overlay, Share box and Versions work only with Spectra's service.
- Branded clients put their socket under another folder name: a setting (`[nextcloud] client = "Nextcloud"`).
- Spectra's service and the official client on the same folders fight over the journal. Spectra's service already warns (`other_client`); Files shows only one provider.
- KDE's scheme has fewer roles than the kit's (no tonal surfaces): the derived surfaces may look flatter than Spectra's own schemes.
- The connect library crate is a new dependency edge (files → connect).

**Picked (you, 2026-12-12, DesktopApps.dc.html):** OM1 (the client's items verbatim in "Nextcloud ▸"); HC3 (no chip, badges only: "if i see the icon i dont need extra synced additional to the green icon"); OP2 (no NEXTCLOUD section with the official client, only badges on the normal places); DC as drawn ("designs look fine": DC1 on KDE, DC3 elsewhere, inferred).

**Also (you, 2026-12-12: "yes"):** with Spectra's own service too, Files' header chip shows only problems (conflicts, a failed folder), never "Synced": the badges say that (174 NF1's chip changes).

**Open:** whether Places' NEXTCLOUD section has an official-client form (that client has no account API on the socket: likely only the synced folders from `REGISTER_PATH`); GNOME's GTK theme colours beyond the accent; whether the shell's own windows also follow the desktop (no: the shell is the desktop).

**Follow-up, the window (you, 2026-12-13: "its kinda uglier there as it has an extra top bar with the window decorations, maybe you can have those (minimize, maximize, close) include in the window ... (i dont want those buttons! on hyprland they dont make sense) ... remember that it is maximized ... opens where one would assume"; "it would fix the other apps too"):** in the kit, for every app window. Built (kit `kde-window`): without Hyprland the desktop places the window, it maps resizable at once, remembers maximized and its size (each app's window memory file, `"desktop"`), a second open maps it again on the current desktop, focus comes from the window. Proposed, not built: `[window] decorations = "auto" | "app" | "system" | "none"` (auto: the app's own buttons on floating desktops, nothing on tiling ones), mockup FilesWindowControls WC1–WC4 (WC1 recommended, inferred). Flaw: a frameless window on KDE loses the title bar's menu (always on top, desktops); Alt+F3 still opens it.
