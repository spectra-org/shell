# 102 Spectra's own windows get their own glyphs
Status: done · Source: you (2026-11-23: "the music window shows up as a terminal in the workspace icon, as does the Home Assistant window") + inferred (how)

**Decision:** two parts.
- **The music app gets its own app id** `spectra-music` (`//@ pragma AppId` in music-app.qml; the entry file is the root of its own qs process, so the pragma applies there), and its desktop entry `StartupWMClass=spectra-music`. Hyprland class `spectra-music`; desktop lookups, taskbars and window rules see it as the music app.
- **The bar's window glyphs know Spectra's windows** (shell/modules/bar/ownWindows.js, pure): app id `spectra-music` → music_note, `spectra-home` → home, `spectra-calendar` → calendar_month; app id `spectra` (the shell's process: one app id per process in Quickshell 0.3.2, so the home overview can't get its own) by **exact title**: "Spectra Music" → music_note, "Spectra Home" → home, "Spectra Calendar" → calendar_month, "Spectra Settings" → settings (the gear; inferred, 2026-12-25: the fallback glyph read as a wrong logo), "Spectra Welcome" → waving_hand (you, 2026-12-25), any other → `looks` (a Spectra glyph). Everything else: desktop entry category as before (fallback terminal).

**Why:** the bar resolves glyphs in the shell from Quickshell's Hyprland toplevels (`DesktopEntries.heuristicLookup(class)`), not from the daemon; class `spectra` has no desktop entry in a dev run (and with the music package installed, `StartupWMClass=spectra` would have made the home overview a music note). The suggested `crates/hyprland` option (an `app` key derived from class + title) doesn't apply: the daemon never feeds these glyphs, and titles stay out of it (009).

**Privacy:** a title is read only for windows whose class is `spectra` (Spectra's own), only compared with the fixed list, never stored or sent. Other windows' titles are still never read.

**Flaws:** Hyprland rules written for the music app as `class ^spectra$` + `title ^Spectra Music$` stop matching (the user has none; AGENTS.md shows the new rule). The glyph table is a second place that knows the window titles (AppWindow titles live in MusicWindow.qml, HomeWindow.qml). The calendar has no window yet; its entries are ready. Not checked live in Hyprland (gallery and the pure tests only).

**Open:** `looks` as the Spectra glyph (inferred; a custom Spectra icon would need an image, not a font glyph).
