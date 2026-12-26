# 197 The next leaves as nodes (audio, battery, brightness, bluetooth) and the bar's first `many` contract, `indicator@1`
Status: accepted (you, 2026-12-26: "yes"; audio first, building on `leaves`) · Source: you (2026-12-26: indicator@1 now; one decision, leaves one by one; power and brightness in Rust; bluetooth a QML adapter plus a Rust pairing node; audio a Quickshell adapter; a node ships its popout; audio first) + inferred (shapes, names)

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
- Whether the OSD becomes a host with a `level@1` contract (later) or keeps reading `audio@1`/`brightness@1` directly (now).
- Battery-less machines: `power@1` absent vs present with no batteries.
