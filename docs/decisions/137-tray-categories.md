# 137 Tray groups by desktop category
Status: done (merged 2026-11-27, spectra 0.3.0) · Source: you (2026-11-26: later; 2026-11-27: go) + inferred (matching order, the details below)

**Why:** a chat group had to list every app (`zapzap`, `signal-desktop`, …); a new chat app needed a config edit.

**Decision:** a `[[bar.tray.groups]]` also takes `categories = ["InstantMessaging", …]` (freedesktop Categories, case matters).
- **Order:** by hand ("Move to group", 119) first, then every group's `items` (explicit, in their order), then `categories`: the first group listing one of the item's desktop categories. Inside a group, `items` order first, category members after in tray order. An item no group takes stays in the rest, as today.
- **Finding the desktop file (inferred):** Quickshell gives no PID and the daemon never sees tray items, so no process lookup. The item's id and title (app keys as in 119) are compared with the desktop entries' file name, then `StartupWMClass`, then the `Exec` program (the word after `env`), then `Name`; the first rank with a hit wins, no prefix guessing. Window titles are not used (009).
- **Validation:** a category is not empty and sits in one group only (like `items`).
- Matching is `shell/modules/bar/trayMatch.js` (`entryFor`, `assign`), tested with fake desktop entries: `tools/tray-match-test/run.sh`.

**Flaws:** an item whose id, title and desktop file share no name (an AppImage, a wrapper script with another `Exec`) is not found: list it in `items`. `NoDisplay` desktop files are not in Quickshell's list, so their tray items never match a category. Categories are what the app's author wrote (Teams is `Network;InstantMessaging`, Steam `Network;FileTransfer;Game`), so a broad one like `Network` takes more than expected.
**Open:** a `categories` match shown in the menu ("in group chat by category"); matching by the process's real executable if Quickshell ever exposes the SNI owner.
