# network node

Provides `network@1` (docs/contracts/network.md): Wi-Fi and the wired link from NetworkManager through Quickshell.Networking (166 NW3), as a QML adapter node (`process = "qs"`): the router starts it in the shell's qs (`shell/core/RouterHost.qml` loads `Node.qml`), it publishes the state and answers the commands.

## How it works now
- State: today's Wi-Fi view (`present`, `enabled`, `hardware`, `connectivity`, `wired`, `scanning`, `current`, `networks` saved-in-range first then by signal, `failed`), from Quickshell.Networking's devices and networks. `enabled` is NetworkManager's switch and no rfkill soft block, from `radios@1` (a `Radios { node: "network" }` consumer).
- Commands: `set_enabled` (on also lifts rfkill's Wi-Fi block through `radios@1`'s `block`), `scan`, `connect` (a saved or open network, or `connectWithPsk` with the password), `disconnect`, `forget`; an unknown network or no Wi-Fi device answers an error.
- Event: `connection_failed` (and `failed` in the state) when NetworkManager reports a failure; `wrongPassword` for no secrets, a Wi-Fi client failure or an auth timeout.
- It is the only Wi-Fi code in the shell: the bar entries, the popout, the settings page and facts and the welcome draw `Network {}` (`shell/designs/minimal/`). The captive portal's sign-in page is their own action (`AppScope.openUrl`).
