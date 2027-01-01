# network node

Provides `network@1` (docs/contracts/network.md) and the bar's Wi-Fi item in `indicator@1`: Wi-Fi and the wired link from NetworkManager through Quickshell.Networking (166 NW3), as a QML adapter node (`process = "qs"`): the router starts it in the shell's qs (`shell/core/RouterHost.qml` loads `Node.qml`), it publishes the state and answers the commands.

## How it works now
- State: today's Wi-Fi view (`present`, `enabled`, `hardware`, `connectivity`, `wired`, `scanning`, `current`, `networks` saved-in-range first then by signal, `failed`), from Quickshell.Networking's devices and networks. `enabled` is NetworkManager's switch and no rfkill soft block, from `radios@1` (a `Radios { node: "network" }` consumer).
- Commands: `set_enabled` (on also lifts rfkill's Wi-Fi block through `radios@1`'s `block`), `scan`, `connect` (a saved or open network, or `connectWithPsk` with the password), `disconnect`, `forget`; an unknown network or no Wi-Fi device answers an error.
- Event: `connection_failed` (and `failed` in the state) when NetworkManager reports a failure; `wrongPassword` for no secrets, a Wi-Fi client failure or an auth timeout.
- **The bar item (`item.js`):** the Wi-Fi glyph by signal (LAN when wired, dimmed `off` when off or not connected, `warn` behind a portal, pulsing while connecting); none without a Wi-Fi device. Its action is the popout (the host's).
- **Popout (`NetworkPopout.qml`, the view `network-popout`):** the Wi-Fi card the bar's popout host loads (`ViewSlot`) (with `[bar.status]` as `cfg`), from network@1 and radios@1 (airplane mode, rfkill; Bluetooth "on" = present and not blocked), using minimal's radio rows (its extras, `Spectra.Design.Minimal`: the view is minimal's only). The rows are keyed by name (`NetModel`) and keep their order while a card is open, so a patch keeps the password card, its text and focus; opening a secured row keeps the popout pinned (`keep()`) and focuses the field.
- It is the only Wi-Fi code in the shell: the settings page and facts, the panels and the welcome draw `Network {}` (`shell/designs/minimal/`). The captive portal's sign-in page is their own action (`AppScope.openUrl`).
