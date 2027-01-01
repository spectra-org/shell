# 197 The next leaves as nodes (audio, battery, brightness, bluetooth) and the bar's first `many` contract, `indicator@1`
Status: done (you, 2027-01-01: "works, merge it"; all four leaves merged) · Source: you (2026-12-26: indicator@1 now; one decision, leaves one by one; power and brightness in Rust; bluetooth a QML adapter plus a Rust pairing node; audio a Quickshell adapter; a node ships its popout; audio first) + inferred (shapes, names)

**Decision:** the second step of 195 after 196. Four leaves become nodes, built, tested by you and merged **one at a time**, in this order: **audio, battery, brightness, bluetooth**. With the first one comes `indicator@1`, the first `many` contract: every simple bar item is an indicator the design draws; wifi moves onto it too.

**`indicator@1` (kind `many`):** each provider publishes its item(s): `{id, icon, label, tooltip, badge, tone (normal|active|warn|urgent), popout, actions {primary, secondary, scroll}}`. The bar config keeps naming items (`audio`, `wifi`, `battery`…), now matched to indicator ids. The **design draws** every indicator the same way; specials (workspaces, tray, the status pill, modes) stay as they are.

**Popouts (you: "node ships its popout"):** `popout` names a QML visual the node ships (the mixer, the network list, the device list), built from the design's tokens (Look, Theme); a design may replace it later (option C of 195's "who draws", for popouts).

**The leaves:**
| Leaf | Contract | Provider | Consumers moving |
|---|---|---|---|
| audio (1st) | `audio@1`: sinks, sources, default, volume, mute, app streams; commands set volume/mute/default | QML adapter over Quickshell.Services.Pipewire | bar audio item + popout (mixer), OSD volume/mic, volume keys, settings |
| battery (2nd) | `power@1`: batteries, on AC, time left, profile; commands set profile, power actions | Rust node over the power crate (UPower, power-profiles, logind) | bar battery item + popout, lock card, low-battery notice; idle and lock read it; QML stops reading UPower |
| brightness (3rd) | `brightness@1`: per monitor + keyboard backlight; commands set | Rust node over the brightness crate | OSD brightness/backlight, keys |
| bluetooth (4th) | `bluetooth@1`: adapter, devices, connect/disconnect/power; `pairing@1`: PIN/confirm prompts as events, answers as commands | QML adapter over Quickshell.Bluetooth; Rust pairing node (radios' agent) | bar bluetooth item + popout, settings devices, the pair prompt |

Each leaf: contract + fakes + suite (`tools/contracts/gen`), node, consumers moved, the old path removed, gallery renders identical, `tools/router-test` extended, full `nix flake check`. Rust mic blocking (capture) stays outside `audio@1` for now.

**Why:** the leaves are small and well known; together they prove a `many` contract, Rust and QML providers side by side, a node that ships a visual, and OSD as a consumer.

**Flaws:**
- `indicator@1` fixes the shape of a bar item before a second design exists; a field LCARS needs later is a minor (additive) or `@2`.
- Popouts shipped by nodes keep the minimal look in the node until a design overrides them.
- `power@1` gathers battery, profiles and power actions; it may want splitting later.
- Two Bluetooth nodes for one feature (adapter and pairing).
- Audio first is the biggest leaf: the mixer, app streams and OSD in one go.

**Open:**
- Indicator ordering and grouping in the bar (today's config order, or a `group` field).
- Whether the OSD becomes a host with a `level@1` contract (later) or keeps reading `audio@1`/`brightness@1` directly (now). Settled by 198 (Phase 3: OSD): a host with `level@1`.
- Battery-less machines: settled with the battery leaf (present, no batteries).
- Done (199, branch `skeletons`): the airplane switch (`AirplaneRow`) uses `radios@1`'s `set_airplane` (a minor); `shell/modules/radios` is gone. The v1 `airplane` message stays for `spectra airplane` (the CLI).
- Done (199, branch `skeletons`): the battery glyph and level are `power@1`'s `glyph` and `level` (a minor, `crates/power/src/node/battery.rs`); minimal's `BatteryRules` keeps only its words (`formatTime`) and `BatteryTone` a fallback for batteries power@1 does not rate (a lock row's peripherals and phones).

**Audio, the 1st leaf: built** on `leaves` (2026-12-26), not yet tried live: `contracts/audio@1`, `contracts/indicator@1`, `nodes/audio` (adapter, bar item, mixer), wifi moved onto `indicator@1` with its popout in `nodes/network`, the bar, OSD, volume keys and the game overlay's mic on the contracts, `shell/modules/audio` gone. There are no settings audio parts to move. Gallery renders unchanged.

**Settled while building audio (inferred, 2026-12-26; overrule any):**
- **`indicator@1` items, refined:** besides the planned fields, `outline` (never fill the glyph: a TV), `busy` (pulses: Wi-Fi connecting), `level` (0–1 or null: the ring and line looks), `levelIcon` (the volume look's speaker by volume), `choices` (`{id, icon, outline, label, active}`: the outputs look) and a fifth tone `off` (a radio that is off, dimmed). `actions` are action names; `popout` and `none` are the host's, the rest go to the provider as `act {id, action, dir, choice}`. The provider's state is `{items}`.
- **Looks stay the design's:** `[bar.audio] look`, the clicks, the wheel and the popout keys are read by the one delegate (`BarIndicator`, with `BarIndicatorChoices`); the bar's table for an item is `[bar.<id>]` (Wi-Fi: `[bar.status]`).
- **Settings that shape an item come through config@1:** the audio node reads the top-level `[bar.audio]` (`skip`, `skip_inputs`, `icons`, `step`, `max`) via a new node.toml key, `config = "bar.audio"`. A monitor's own `[bar.monitors.<m>.audio]` no longer changes the item's outputs, symbols or the wheel's step (its look, clicks and mixer still follow it).
- **`audio@1`:** `form` per device (from its hints; `icons` is the consumer's), `output`/`input` levels, streams with the app name only; commands `set_volume`, `change_volume` (relative, clamped, rounded: the keys, the wheel, slider steps), `set_muted`, `set_default`. No per-stream commands: today's mixer has no app rows.
- **Popouts:** a node's popout file is loaded by the bar's host from the node's folder (`Router.nodeFile`: where the router started it, else `SPECTRA_NODES`, else the package's `nodes/`), imports `Spectra.Contracts` and a new `Spectra.Design` (the design's core, tokens, blocks and radio rows; the gallery has its own alias), and talks as the shell (so the shell node needs what popouts use; the graph check lets a node's files read the contracts it provides).
- **`radios@1` gains `airplane`** (additive, the feature's rule: on when all radios are blocked, off when none), so the Wi-Fi popout needs no shell module; "Bluetooth on" in its airplane note is now present and not blocked.
- **`many` in QML:** generated commands take the provider first (`act(node, …)`); the suite targets its provider.
- **Stable rows:** every patch is a new state object, so lists are keyed: the mixer's devices by id and the Wi-Fi rows by name (`ScriptModel`, as the Wi-Fi fix on master: `NetModel`, `BarPopoutState.keep()`), the status pill's slots and the outputs look's choices rebuilt only when they change.

**Flaws (audio):**
- The volume keys and the OSD now need the daemon (the router); before, they worked from qs alone.
- Until the audio node publishes, the bar's audio entry takes no space (before: `no_sound`).
- Per-monitor `skip`/`icons`/`step`/`max` for the bar item are gone (above).
- `Spectra.Design` re-exports design internals (the radio rows) to nodes; a second design will need its own.

**Battery, the 2nd leaf: built** on `battery` (2026-12-31), not yet tried live: `contracts/power@1`, `nodes/power` (node.toml, popout), the node in `crates/power/src/node` (a Rust node linked into the daemon), the bar's battery item on `indicator@1`, the lock card on `power@1`, QML reads no UPower, the lock's UPower probe and `state.lock.upower` gone, client `power_profile` gone. Gallery renders unchanged.

**Settled while building battery (inferred, 2026-12-31; overrule any):**
- **Battery-less machines** (the open item): `power@1` is **present with no batteries** (`present` false, `batteries` empty, profiles as usual); no battery item. Absent stays for "no node".
- **`power@1`:** the laptop's aggregate (UPower's DisplayDevice) as flat fields plus `batteries` (laptop and wireless peripherals: device kind, model, percent, charge, time) for the lock card; `low`/`critical` from `[power]` (config@1); commands `set_profile` and `act {action: suspend|hibernate|poweroff|reboot}` (logind, polkit may ask). Nothing in the shell sends `act` yet: the launcher keeps its own power commands.
- **`indicator@1` gains `charge`** (`none`, `charging`, `low`, `critical`; optional): the five tones cannot say the battery's colours (charging primary, low peach, critical on a disc). The item has no `level`, and a level-less item on its own now takes a control-sized slot (the `output` look stays icon-sized).
- **The daemon's consumers** (low and critical notices, rules, idle, stats, battery mode, the lid) keep reading the power feature's `state.power`: a feature cannot read a contract yet. The feature and the node each watch UPower through the same port.
- **`[power] enable = false`** now also empties the lock card's laptop and peripherals (before: QML read UPower regardless).

**Flaws (battery):**
- Two UPower watchers in the daemon (feature and node) until features can consume contracts.
- Any node that needs `power@1` can power off the machine; there is no per-command permission.
- The glyph rule is written twice (Rust for the bar, QML for the popout and the lock).
- A look chosen for the battery item (`ring`, `bar`) has no level to fill.

**Brightness, the 3rd leaf: built** on `brightness` (2026-12-31), not yet tried live: `contracts/brightness@1`, `nodes/brightness` (`crates/brightness/src/node.rs`), the OSD's brightness and keyboard rings, the brightness and keyboard keys and Caelestia's brightness globals on the contract. The OSD reads it directly (no `level@1` host). Gallery renders unchanged.

**Settled while building brightness (inferred, 2026-12-31; overrule any):**
- **The node sits beside the module** and does not replace it: it keeps the module's last state from the daemon's start (the bus does not replay) and turns commands into the module's bus events. The CLI, idle dim and `[brightness]` are as before.
- **`brightness@1`:** `monitors` (`name`, `percent`; a list, so a removed monitor goes), `keyboard` (`level`, `max`; max 0 without one). Commands `set`, `step` (null monitor: all), `key` (`[brightness] keys` picks the screens), `set_keyboard`, `step_keyboard`; an error with nothing to control. No events.
- **v1:** the shell-only client messages `brightness_key` and `kbd_brightness` are gone; `state.brightness`, `state.kbd_backlight` and the CLI's `brightness` message stay (the module still publishes them).

**Flaws (brightness):**
- The values are in the daemon twice (v1's `state` and the contract) until v1's state goes.
- A command answers ok once the module has it, not once the monitor was written (as before: failures are logged).

**Bluetooth, the 4th leaf: built** on `bluetooth` (2026-12-31), not yet tried live by you: `contracts/bluetooth@1` and `pairing@1`, `nodes/bluetooth` (QML adapter, bar item, popout), `nodes/pairing` (Rust, the radios crate's agent), Settings › Bluetooth and the status pill on the contracts, `shell/modules/bluetooth` and `state.radios.pairing` (with the client messages `bluetooth_pair`, `bluetooth_pair_reply`) gone. Gallery renders unchanged (a new board: a PIN). `tools/bluetooth-live-test` drives it on a nested Hyprland against fake-radios.

**Settled while building bluetooth (inferred, 2026-12-31; overrule any):**
- **`bluetooth@1`:** today's view as the state (`present`, `enabled`, `discovering`, `paired`, `found`; a device `{path, name, icon, connected, connecting, battery (-1 unknown), named}`); the BlueZ path is the id; `icon` stays BlueZ's name and the design picks the glyph (`glyphs.js` `device()`). Commands `set_enabled` (lifts rfkill's block via `radios@1`, then retries Powered), `discover`, `connect`, `disconnect`, `forget`. No events.
- **`pairing@1`:** the state holds the pairing (`{device, step, passkey, error}`, a failure for 6 s) so a popout opened later still shows it; the questions are also `asked` events and the end an `ended` event. Commands `pair {device}` and `answer {accept, pin}`.
- **PIN and passkey entry (new):** the agent no longer refuses RequestPinCode / RequestPasskey: they are the steps `pin` and `passkey`, and the pair card gets a field (the Wi-Fi password field's look) that takes the keyboard (the card calls the popout's `keep()` first). Built without a mockup round: the board "Pair: enter a PIN" in `BluetoothPopout` is the look to judge. The PIN crosses the daemon's socket as a command argument (`spectra graph watch pairing@1` shows it); never logged or kept.
- **The pairing node is its own daemon node** (`nodes/pairing`, `crates/radios/src/pairing/node.rs`, its own `System` and agent), not part of the radios node; the bluetooth node `needs` it because its popout asks it.
- **The Bluetooth item** is the bluetooth node's `indicator@1` item (`popout = "Popout.qml"`), drawn by `BarIndicator` in the status pill and as the lone `bluetooth` entry; its popout gets `[bar.status]` like Wi-Fi's. `RadioSlot` is gone. The popout's Wi-Fi "on" (for the airplane note) is now `radios@1`'s Wi-Fi present and not blocked, as the Wi-Fi popout does for Bluetooth.

**Flaws (bluetooth):**
- Bluetooth power, devices and pairing now need the daemon (the router); before, all but pairing worked from qs alone.
- A legacy PIN device pairs now; a wrong PIN fails with BlueZ's error and a new Pair is needed.
