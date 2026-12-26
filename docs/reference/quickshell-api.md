# Quickshell API notes (verified)

Checked against Quickshell **v0.3.1** source (quickshell-mirror/quickshell) on 2026-09-13. Re-check after version bumps.
nixpkgs now ships **0.3.2** (2026-10-22): adds `Quickshell.WindowManager`; `Quickshell.Io` has `Socket`, `SocketServer`, `SplitParser`, `IpcHandler`; services: Mpris, Notifications, Pam, Pipewire, Polkit, SystemTray, UPower, Greetd. No generic D-Bus.

- **`PanelWindow`** (module `Quickshell`): `anchors`, `exclusiveZone` (int, needs 1 or 3 anchors), `screen`, `color`.
- **`Quickshell.Hyprland`**:
  - `Hyprland.workspaces` / `.monitors` / `.toplevels` are ObjectModels: use directly as `model:`, or `.values` for a JS array.
  - Also `Hyprland.focusedWorkspace`, `Hyprland.focusedMonitor`, `Hyprland.activeToplevel` (has `.title`; window class is under `.lastIpcObject.class`), and `Hyprland.dispatch(request)`.
  - `HyprlandWorkspace` has `id`, `name`, `active`, `focused`, `toplevels`.
- **`GlobalShortcut`** (also `Quickshell.Hyprland`): `appid` (default `"quickshell"`), `name`, `description`; signals `pressed()`/`released()`. Bind in Hyprland as `<appid>:<name>`.
- **Overlay keyboard focus:** `import Quickshell.Wayland`, then on a `PanelWindow` set `WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive` (`None`/`OnDemand`/`Exclusive`; `None` for panels that must never take typing, like the popups and the OSD) and `WlrLayershell.layer: WlrLayer.Overlay`.
- **Apps:** `DesktopEntries.applications` (ObjectModel, excludes Hidden/NoDisplay). Each entry has `name`, `genericName`, `comment`, `icon`, `keywords`, `command`, `execute()`. `DesktopEntries.byId(id)`.
  - Also verified in 0.3.2 qmltypes: `DesktopEntry` has `id`, `runInTerminal`, `workingDirectory` (and `command` as a list).
  - `entry.execute()` runs it directly; for `runInTerminal` entries run `[terminal..., ...command]` yourself.
- **Processes:** `Quickshell.execDetached([...])` takes an argv list with no shell; use `["sh","-c",...]` if a shell is needed.
  - `execDetached` has a second overload: `execDetached({command: [...], workingDirectory: "..."})`.
- **Files:** `Quickshell.Io.FileView` (`path`, `watchChanges`, `text()`); `Process` + `StdioCollector` for command output.
- **Nix:** `quickshell` (0.3.1) and `antonio-font` are in nixpkgs-unstable. Home-manager has `programs.quickshell` (`enable`, `package`, `configs.<name>`, `activeConfig`, `systemd.enable`).
- **Unverified:** notification server and D-Bus module paths. Check `quickshell.org/docs/v0.3.1/types/` before use.

## Bar facts (source-verified against 0.3.2, 2026-10-29)

- **Lua dispatch:** `HyprlandWorkspace.activate()` and `Hyprland.usingLua` already speak Lua (`hl.dsp.focus({ workspace = "N" })`). `hyprctl dispatch 'hl.dsp.focus({workspace = 1})'` returns `ok`; the old `workspace 1` fails. Verified at bar acceptance (2026-10-30): `hl.dsp.focus({ monitor = "…" })` and `hl.dsp.workspace.toggle_special("…")` work.
- **`Quickshell.Hyprland`:** `rawEvent(event)` with `event.name` / `event.data` (Quickshell does not track `activespecial`, so use this), `usingLua`, `dispatch()`, `monitors`, `workspaces`. `HyprlandWorkspace`: `id`, `name`, `active`, `focused`, `monitor`, `toplevels`, `activate()`. `HyprlandMonitor`: `name`, `activeWorkspace`, `lastIpcObject`.
- **`HyprlandWorkspace.toplevels` can keep a window that left (0.3.2 source, src/wayland/hyprland/ipc, 2026-12-21):** the `movewindowv2` handler moves a window between the lists, but `refreshToplevels()` (j/clients, also run on connect and `configreloaded`) only sets the window's `workspace` and inserts it into the new list, never taking it out of the old one; and a `movewindowv2` to a workspace Quickshell does not know yet is dropped. `HyprlandToplevel.workspace` is set by both paths, so group `Hyprland.toplevels` by it (the bar: `shell/modules/bar/Toplevels.qml`) and refresh after moves settle.
- **`Quickshell.Services.SystemTray`:** singleton `SystemTray.items`. `SystemTrayItem`: `id`, `title`, `status`, `category`, `icon`, `tooltipTitle`, `tooltipDescription`, `hasMenu`, `menu`, `onlyMenu`, `activate()`, `secondaryActivate()`, `scroll(delta, horizontal)`, `display(parentWindow, relativeX, relativeY)`.
- **`Quickshell.Services.Pipewire`:** `Pipewire.defaultAudioSink`, `Pipewire.defaultAudioSource` (mic), `PwObjectTracker { objects }`. `PwNode`: `ready`, `audio`, `name`, `description`, `nickname`. `PwNode.audio` is a `PwNodeAudio` (null until the node is ready and tracked): `muted`, `volume` (both writable), `volumes`.
- **Pipewire devices (052, verified 2026-11-19 against 0.3.2 qmltypes and live PipeWire):** `Pipewire.nodes.values` lists every node; output devices are `n.type === PwNodeType.AudioSink` (17), inputs `PwNodeType.AudioSource` (streams are AudioOutStream/AudioInStream, `isStream` true). `description` and `name` are there untracked; `properties` (QVariantMap: `device.form-factor`, `device.icon-name`, `device.icon_name`, …) is empty until a `PwObjectTracker` tracks the node. `PwNode.audio` is non-null for audio nodes even untracked. `Pipewire.preferredDefaultAudioSink` / `preferredDefaultAudioSource` are writable (`setDefaultConfiguredAudioSink`); `defaultAudioSink` is read-only and follows. Absolute imports in a qs file need a `file:` URL.
- **`SystemClock`** (`Quickshell`): `precision`, `date`, `hours`, `minutes`, `seconds`. Not used (0.3.2 source, `src/core/clock.cpp`): it waits for the next minute on a `QTimer`, which runs on the monotonic clock and so not during sleep, so it shows the old time for up to that long after a wake. Time on screen comes from `shell/core/WallClock.qml`.
- **Platform menus:** `SystemTrayItem.display()` needs `//@ pragma UseQApplication` at the top of the root QML file; without it right-click menus fail with "not started in QApplication mode" (2026-10-30).

## Lock and idle facts (0.3.2, from the qmltypes; run status at acceptance)

- **`Quickshell.Wayland.WlSessionLock`:** `locked` (set it to lock), `secure` (the compositor confirmed), `surface` (a component, one `WlSessionLockSurface` per screen).
- **`WlSessionLockSurface`:** `screen`, `color` (keep it opaque).
- **`Quickshell.Services.Pam.PamContext`:** `config`, `configDirectory`, `start()`, `respond(text)`, `responseRequired`, signal `completed(PamResult)`.
- **`Quickshell.Wayland.IdleMonitor`:** `enabled`, `timeout` (seconds, double), `respectInhibitors`, `isIdle`.
- **Hyprland Lua DPMS:** `hl.dsp.dpms({ action = "on"|"off"|"toggle", monitor = … })`. Checked in the 0.56.2 source, **unverified until acceptance** (never dispatched yet).

## Media facts (`Quickshell.Services.Mpris`, 0.3.2, from the qmltypes; 042)

- **`Mpris.players`:** list of `MprisPlayer`, discovered asynchronously after start.
- **`MprisPlayer` properties:** `identity`, `dbusName`, `isPlaying`, `canControl`, `canTogglePlaying`, `canGoNext`, `canGoPrevious`, `canSeek`, `position` (seconds, writable; updated only on `positionChanged()`, so call it to refresh), `positionSupported`, `length`, `lengthSupported`, `trackTitle`, `trackArtist`, `trackAlbum`, `trackArtUrl`.
- **`MprisPlayer` methods:** `togglePlaying()`, `play()`, `pause()`, `next()`, `previous()`, `stop()`, `seek(offset)`.

## Tray menu facts (0.3.2 source, src/core/qsmenu.cpp, src/dbus/dbusmenu; 050)

- **`QsMenuOpener.menu`** refs the handle: on a `SystemTrayItem.menu` (DBusMenuHandle) the first ref creates the DBusMenu and loads the whole layout (`GetLayout(0, -1)`); dropping the **last** ref deletes the whole DBusMenu, so every `QsMenuEntry` from it dies too. Keep one opener on the root while showing a submenu (Caelestia keeps its root SubMenu in the StackView).
- **A submenu entry as `menu`:** `refHandle` is a no-op for entries; `ref()` sends the item the DBusMenu `opened` event. There is no AboutToShow or explicit layout call in QML. A further ref on the root handle (refcount > 1) re-reads the whole layout (`rootItem.updateLayout()`), which picks up children an app filled in late.
- **Entry fields:** `text`, `icon`, `enabled`, `isSeparator`, `hasChildren`, `buttonType` (QsMenuButtonType: None, CheckBox, RadioButton), `checkState`; calling `triggered()` sends `clicked`.

## Hyprland layer facts (Hyprland 0.57.1 source and a nested repro, 2026-11-20)

- **Layer mapped under fullscreen stays invisible:** a Background or Bottom layer surface that maps while its monitor's active workspace has a fullscreen window keeps fade alpha 0 (`hyprctl layers` shows `a: 0`). `CLayerSurface::onMap` skips the fade-in under fullscreen, and leaving fullscreen (WorkspaceAnimationController) resets alpha only for Top layers. Switching workspaces does not fix it; only a remap does. Layers mapped before the fullscreen keep `a: 1`. Worked around by `shell/designs/minimal/FullscreenRemap.qml` (wallpaper, desktop widgets).
- **`HyprlandWorkspace.hasFullscreen` at startup:** the monitor list (and `activeWorkspace`) arrives before the workspace list, so for a moment `hasFullscreen` reads false on a fullscreen workspace. `activeWorkspace.lastIpcObject.hasfullscreen` is defined only once the workspace data is in.

## Networking and Bluetooth (0.3.2 qmltypes and source, 2026-12-08; 166)

- **`Quickshell.Networking` covers Wi-Fi (NetworkManager only):** singleton `Networking`: `devices` (ObjectModel), `wifiEnabled` (writable: NM's WirelessEnabled), `wifiHardwareEnabled`, `connectivity` (`NetworkConnectivity` Unknown/None/Portal/Limited/Full), `canCheckConnectivity`, `connectivityCheckEnabled` (writable), `checkConnectivity()`. `WifiDevice` (`type === DeviceType.Wifi`): `networks` (ObjectModel of `WifiNetwork`), `scannerEnabled` (writable; RequestScan on a rate limit while on), `mode`. `WiredDevice`: `hasLink`, `linkSpeed` (Mb/s), `network`. `Network`: `name` (the SSID), `connected`, `known` (a saved connection), `state` (`ConnectionState` Connecting/Connected/…), `stateChanging`, `connect()`, `disconnect()`, `forget()`, signal `connectionFailed(ConnectionFailReason)` (NoSecrets, WifiClientDisconnected, WifiClientFailed, WifiAuthTimeout, WifiNetworkLost). `WifiNetwork`: `signalStrength` (0-1, the strongest AP of that SSID: APs are merged by SSID), `security` (`WifiSecurityType`: Open and Owe are unlocked), `connectWithPsk(psk)` (AddAndActivateConnection with the psk: the secret goes from QML straight to NM). Saved networks out of range are listed too (from the device's AvailableConnections). Missing: the band/frequency, hidden networks, enterprise (802.1X) setup, VPN. Used as is: Spectra's daemon has no Wi-Fi code.
- **`Quickshell.Bluetooth` covers BlueZ but pairing questions:** `Bluetooth.defaultAdapter` / `adapters` / `devices`. `BluetoothAdapter`: `enabled` (writable: Powered; fails while rfkill blocks it), `state` (`BluetoothAdapterState` incl. Blocked), `discovering` (writable: Start/StopDiscovery; BlueZ stops it when qs's connection goes), `discoverable`, `pairable`, `devices`, `dbusPath`. `BluetoothDevice`: `name` (Alias), `deviceName`, `address`, `icon` (BlueZ's icon name), `connected`, `paired`, `bonded`, `trusted`, `state` (Connecting/…), `pairing`, `batteryAvailable`, `battery` (0-1, from Battery1), `dbusPath`, `connect()`, `disconnect()`, `pair()`, `cancelPair()`, `forget()`. No agent API: `pair()` from qs gets BlueZ's default agent (or none: just-works only), so Spectra pairs from the daemon with its own `org.bluez.Agent1` (crates/radios).
- **rfkill (airplane mode) is in neither:** the daemon reads and writes /dev/rfkill (crates/radios).
- **A stored Promise `resolve` must be called plainly** (verified, qs 0.3.2): `pending[id]?.(value)` crashes qs or silently never settles the Promise; take it into a variable and call `resolve(value)`.
