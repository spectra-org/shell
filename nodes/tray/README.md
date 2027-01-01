# tray node

`tray@1` (the StatusNotifierItem tray) from Quickshell's `SystemTray`, with the bar's tray entry and the item menu as views (198). A QML adapter node in the shell's qs.

## How it works now
- **`tray@1` (`Node.qml`):** every item, passive ones too: `key` (the id, `#2` … when items share one), `id`, `title`, `icon` (a URL only this qs resolves), `status`, `hasMenu`, `onlyMenu`, `categories` (of the desktop file the item belongs to), and `placed` (the groups set by hand). Commands: `activate`, `secondary`, `scroll`, `place`, `forget`. **No tooltip and no menu** pass the router: apps put track titles, file and account names there. The title does (the app's name by the SNI spec; grouping matches on it).
- **Groups set by hand** ("Move to group"): the node keeps them in `$XDG_STATE_HOME/spectra/tray-groups.json`, watched.
- **The bar entry (view `tray`, `TrayBar.qml`):** `tray`, or `tray:<group>` (the view with that `arg`), with `[bar.tray]` as `cfg`: groups (`groups.js`, matching in `trayMatch.js`), pills or one divided pill, collapsed groups, icon tint (`TrayIconImage.qml`). A click activates (a menu-only item opens its menu), middle click the secondary action, the wheel scrolls, hover or right click opens the menu.
- **The menu (view `tray-popout`, `TrayPopout.qml`):** a popout the bar's host draws (`popouts` kind `view`, `{view, arg: <key>, cfg}`). It reads the item's DBusMenu from Quickshell's tray item in this qs (found by the key, `itemKeys.js`): entries, submenus, checks, glyphs (`menuSymbols.js`), and on a pinned one the footer (`TrayMenuFooter.qml`: "Move to group", the tray id).
- Both views use minimal's extras (the tinted icon, its motion), so they are minimal's only; `tray@1` is what another design's tray view would read.
- The tray needs the router: no tray while the daemon is down (the items stay registered and come back with it).
