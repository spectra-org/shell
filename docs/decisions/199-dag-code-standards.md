# 199 Code standards for the node architecture
Status: done (accepted you, 2027-01-01; cleanup merged, you 2027-01-02: "works all") · Source: you (2027-01-01: "its hard to justify 300 - 500 loc. mostly happens only when coding bad"; "dont split stuff that doesnt make sense to split, but if it is okay you could do dir and multiple files"; "lets first just focus on the DAG refactor and make it good from now on so we dont need to refactor that as well"; picked the rules below from a review; `badge`: keep it) + inferred (the review's details)

**Decision:** the node architecture (195–198) follows these rules from now on. The code merged so far gets one cleanup pass to meet them. It starts once 198 phase 3 is merged, or earlier for the parts that clash with nothing running.

- **300 lines per file, hard** (Rust tests aside). Over that, split by concern into a folder with several files. Never split mechanically where the pieces don't stand alone. (The kit lint change to 300 for every repo waits on branch `lint-300`; you: "not yet".)
- **Node skeletons:** one shape per node kind, documented in `nodes/README.md`.
  - Rust daemon nodes use a shared helper (follow the bus, publish, run commands) instead of copying the loop.
  - QML nodes have one root pattern and a `need()` helper for "find it or fail the reply".
  - Every node folder has `node.toml`, `unit.toml`, `README.md` and `AGENTS.md`.
  - Users copy exactly this.
- **One live-test lib:** `tools/lib/live.sh` holds the bootstrap, the sandbox, the nested Hyprland, the pointer, the fake system bus and the shell start. Every `tools/*-live-test` uses it, and new ones must.
- **design@1 enforced by the module, not by text:**
  - `Spectra.Design` exports exactly the design@1 list, generated from `designs/design@1.toml`.
  - A design's extras are explicit in its own module, with one source of truth for the extras list (the check reads it, nothing is hand-kept).
  - No `qs.modules.*` in any extras module. Shell data that views need goes through a contract (e.g. sharing through `privacy@1`, battery rules in `power@1`).
- **Gallery pins only:** the gallery feeds components through pinned contract states and contract fakes. Production components carry no gallery override props.
- **Contracts crate is data only:** the contracts and their fakes. Codegen, the design and override checks, and the test kit (suite, helpers) move to their own crates.
- **Generated files:**
  - `contracts/*/schema.json` is no longer committed; nothing reads it, because the router builds schemas from the Rust types.
  - Fake scenarios leave the production consumer QML and go to generated files the gallery imports.
  - Fake icons are small files, not inline data URIs.
- **v1 leftovers listed:** every piece of protocol v1 state still sent for an old consumer is named in the owning decision's Open, with that consumer, so it gets removed. Left after the cleanup: `state.radios` and the v1 `airplane` message, for `spectra airplane` alone (196); `state.brightness`/`kbd_backlight` and the CLI's `brightness` message (197); `state.power` for the daemon's own consumers (rules, idle, stats, the low and critical notices, the lid) and battery mode in QML (`modules/power/Battery.qml`, `Placement`'s poll) (197); `state.modes` beside `modes` for the shell modules that gate on a mode (Sharing, Capture, Layouts, the launcher, the plugin api's `Spectra.modes`, the share gates of the lock, notifications, wallpaper, Nextcloud, settings and plugins) and ModesBar's fallback without a router (198). BarContent reads none of them now.
- **`indicator@1` `badge` stays** (you: "why drop it when i could still need it"). It is for a count or dot on a bar icon: unread mail, waiting notifications, calendar, updates, a low device battery. It gets drawn with its first real use, probably the mail unread count, with a mockup first. Until then providers leave it empty.

**Why:** the architecture is meant to be the reference for users' own nodes. Copied loops, god files and design internals leaking into nodes would be copied too.

**Flaws:**
- The cleanup pass touches almost every node; it has to stay behaviour-identical (gallery, live tests).
- Moving codegen and the checks out of the contracts crate adds crates.
- An enforced design@1 may break a node view that quietly used a minimal type; each such use becomes an explicit extra or a design@1 block.

**Open:**
- Whether a node skeleton gets a generator (`spectra new node`) with the user-nodes work.
- Whether `power@1` rates each battery too (a minor), so the lock's peripheral rows drop `BatteryTone`'s threshold fallback; connect phones would still need one.
- Data not yet in a contract is still passed to its component in the gallery (PrivacyCard, SharingCard, the lock's `fakes`, the apps' `info`): they move with their contracts.

**Settled in the cleanup (inferred, 2027-01-01; overrule any):**
- **The crates sit at the repo root beside `contracts/`:** `contracts-gen` (typed QML, QML fakes, docs, graph docs), `contracts-check` (the uses, design@1 and override checks) and `contracts-test` (the suite, a fake as a provider; a dev-dependency only).
- **`spectra graph schema <id>`** prints the JSON Schema the router checks against, in place of the committed `schema.json`.
- **Fakes reach QML through the `ContractFakes` singleton** (`shell/core/`): empty in the shell; the gallery and probes fill it from the generated `shell/contracts/fakes/all.js`. A page may also import one contract's `fakes/<name>.js`. A generated test checks the shell and the nodes never import the fakes.
- **One fake scenario per line** in the generated fakes, so a file stays short and a diff shows the scenario that changed.
- **`spectra_contracts::get("<id>")`** finds a contract (tests), in place of hand-written `all().find(…)`.
- **`shell/designs/minimal/extras.toml`** is the one list of minimal's extras (types by path, and whole shell modules, now none); `tools/design/gen` writes the `Spectra.Design` and `Spectra.Design.Minimal` qmldirs from it and `design@1.toml`, and the graph check reads it.
- **A shell type outside design@1 and the extras counts as internal** for the design check: a view naming one fails, however it got imported.
- **The daemon-node skeleton lives in the router** (`router/src/node.rs`: `Mirror`, `mirror()`, `parse_command()`), not a node-kit crate: the router already owns `NodeHandle` and `Factory` and depends on `spectra-core`'s bus; a crate for about 100 lines would cost a member and a dependency line per node. Brightness, modes and weather are mirrors; power, radios and pairing talk to their own ports and keep their loops (only the command parsing is shared): their loops differ (jobs, config@1, timers).
- **A QML node's root is its main contract's provider**, the others are properties (audio changed; network, bluetooth, tray, workspaces, privacy were already). `ContractProvider.need(value, reply, error)` is "find it or fail the reply".
- **View ids and files:** a bar view's id is its bar entry, a popout's `<node>-popout`; the file is `<Node>Bar.qml` / `<Node>Popout.qml` (unique across nodes, since gallery pages import several node folders). Renamed: the ids `audio-mixer`, `wifi-popout`, `tray-menu` (now `audio-popout`, `network-popout`, `tray-popout`) and 13 view files. `keys.js` became `volumeSteps.js` (audio) and `itemKeys.js` (tray).
- **`power@1` carries `glyph` and `level`** (a minor) (`normal`/`low`/`critical`, the laptop battery's), from `crates/power/src/node/battery.rs`, the rule the bar item uses. Minimal's `BatteryRules` keeps `charging()` and `formatTime()`; `BatteryTone` uses power@1's `level` and keeps a threshold fallback only for batteries power@1 does not rate (a lock row's peripherals and connect phones). The lock's laptop takes power@1's glyph and level through `LockBatteries.fromPower`.
- **`radios@1` has `set_airplane { on }`** (a minor) (blocks or lifts every radio; refused without rfkill). `AirplaneRow` uses it and `shell/modules/radios` is gone. The v1 `airplane` message stays: `spectra airplane` sends it (its `toggle` needs the state), so the radios feature and `state.radios` stay for the CLI alone; no QML reads `state.radios` now.
- **The live-test lib is a file and a folder:** `tools/lib/live.sh` sources `tools/lib/live/`. Every live test gets a private system bus, also those with no fake on it. A test names only the nodes and contracts it is about (`expect_graph`), not the whole graph. `tools/app-entries-test` counts as a live test.
- **Gallery pins (inferred, 2027-01-01):** a page pins a contract (`Pin`), and cases side by side use `Case`: a consumer created while `ContractFakes.creating` holds its contract keeps that state. A component's own interaction state stays a property pages may set (`opened`, `typed`, `reveal`, TrayPopout's `menu` handle and `initialPath`); the mid-slide workspaces frame is set on the pill by the gallery page.
- **The share look is in `privacy@1`** (inferred): `marks[].look`, per monitor, so the bar takes no `shareLook` or `modes` override; `state.modes` is gone from BarContent.
