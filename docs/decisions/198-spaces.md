# 198 Rendering spaces: designs provide hosts, slots take contracts, one path for native and user components
Status: accepted (you, 2026-12-31: "go"; phases 1 and 2 merged, you 2027-01-01: "seems to all work"; phase 3 merged, you 2027-01-02: "works all") · Source: you (2026-12-31: rebuild the rendering spaces before moving more; "a strict way to add stuff to my bar and it must be the same way for native components and user defined ones"; "the bar itself should be a thing my design provides and another design could provide something completely different or similar"; per-design layout; specials become nodes: "Yes, all"; popouts: "shared code is nice to keep it consistent but it must be the design that decides this"; view API: "a stable api that is same across designs and each design implements its preferences over that but it must have some space to have stuff that is individual"; bar first) + inferred (names, shapes)

**Decision:** the third step of 195; it settles 195's two open items, who draws and layout across designs. Hosts move **before** the remaining services, starting with the bar.

**Spaces are the design's:** a design is a bundle of host nodes (D1 of 195): its bar, popouts, OSD, panels, lock, anything. Another design may ship completely different hosts, or similar ones. The shell gives designs **shared surface helpers** (layer windows per monitor, anchored popouts, focus and grab handling, hover and pin rules: the Wi-Fi focus fixes live there once). A design may use them; it decides.

**Slots take contracts (inferred, you asked):** a host offers slots, each typed by a contract (`indicator@1` items, `view@1` views, later `level@1`, `card@1`, `rows@1`). The design's layout config names which ids go into which slot and in what order. Any provider fits, so a user's node lands in your bar the same way a native one does. The host never knows who made it.

**Two ways into a slot, the same for everyone (who draws: C, made strict):**
1. **Data:** the node publishes a standard contract (`indicator@1` …) and the design draws it.
2. **View:** the node ships a QML view (`view@1`: id, the file, the contracts it reads) built against `design@1`. A design may replace any view by id with its own.

**No privileged items:** today's specials, the workspaces, tray, clock and modes pill, become nodes with views. They take the user path exactly and are the reference examples.

**`design@1`, the stable view API:** every design implements it: tokens (spacing, sizes, type, radii, motion), Theme colour roles, and a small set of blocks (Row, Toggle, Slider, Button, List, Popout frame…). Each design fills them in its own style. A design may add **extras** under its own namespace (`design.minimal.*`, `design.lcars.*`); a view that uses extras declares it and falls back, or is marked as that design's only. The current `Spectra.Design` (minimal's internals) becomes minimal's implementation of `design@1`.

**Popouts:** the design decides how and where they open, using the shared popout helper or its own. The node ships the content (a view); the design draws the frame.

**Layout is per design (you):** each design has its own layout config (`[designs.<name>.layout]` or similar: slots → ids). Switching designs switches layout. A design ships a default.

**Order:**
1. Finish battery, brightness and Bluetooth (197, building now).
2. The bar: the minimal bar as a design host with contract slots, `view@1`, `design@1`, the popout helper, and the specials as nodes.
3. One decision each: the OSD (`level@1`), lock cards (`card@1`), the launcher (`rows@1`), panels and widgets, overlays.
4. Then services (privacy, media, notifications), apps as nodes, and user nodes (the Nix `spectra.nodes` option, a template, docs).

**Why:** one strict path makes users' components first-class and makes your own components their reference. Hosts in the design keep LCARS open. A shared view API keeps views portable, extras keep designs individual, and shared helpers keep focus behaviour consistent.

**Flaws:**
- `design@1` freezes a block set before a second design exists; new blocks are minors, a reshaped one an `@2`.
- Views that use a design's extras are not portable; the fallback rule has to be enforced, e.g. by the graph check.
- Per-design layout means a new design starts from its default, not your arrangement.
- Making workspaces and tray nodes moves compositor and SNI data behind contracts: more contracts (`workspaces@1`, `tray@1`) and some latency on fast updates.
- Rebuilding the bar touches the most-used part of the shell; it must stay pixel-identical (gallery) and be live-tested like the leaves.

**Open:**
- The layout config's exact shape and how the old `[bar]` keys migrate.
- Whether `view@1` views run in the host's qs process only, or may come from another process.
- Where the shared surface helpers live (`platform/` today; a `surfaces` backend node later?).
- How a design overrides a view by id (a file in the design's folder with that id?).

## Plan (inferred, 2026-12-31; overrule any)

**Phase 1 (foundations, branch `spaces`):** `view@1`, `views@1`, `design@1` with its extras rule and check, the shared view host, and the clock as the first special node. **Phase 2:** the rest of the bar (below). **Phase 3:** the other hosts (order step 3).

**`view@1`, a node's view, in node.toml:**
```toml
name = "clock"
process = "none"          # nothing to run: the node only ships views
[[views]]
id = "clock"              # what a layout names; unique across nodes
file = "Clock.qml"        # relative to the node's folder
reads = []                # the contracts its QML reads (in needs or provides)
fits = ["bar"]            # slot kinds: bar (a bar entry), popout, later osd, lock, panel
extras = []               # design extras it uses ("minimal" = design.minimal.*)
fallback = ""             # a file without extras, used under other designs
```
A view's root gets `cfg` (the layout's table for its id, e.g. `[bar.clock]`) and `popouts` (the host's popout state, or null) and declares both. It imports only `Spectra.Design` (design@1), `Spectra.Design.<Name>` for extras, `Spectra.Contracts` and `Spectra` (the shell's read-only api, 184: the time, modes, workspaces). Views run in the host's qs only: a node in another process ships data contracts plus view files the qs loads (198 Open 2).

**`views@1`, the router's own contract (like config@1):** `{views: {<id>: {node, dir, file, reads, fits, extras, fallback}}}` from every node.toml; the shell needs it. The gallery pins the generated `shell/contracts/views.json` (shipped nodes, no `dir`).

**The view host (`shell/core/ViewSlot.qml`, shared, not the design's):** `ViewSlot { view: id; slot: "bar"; cfg; popouts }` looks the id up in views@1, refuses a view that does not fit the slot, takes the fallback (or nothing) when the view's extras are not the running design's, and loads the file with `cfg` and `popouts`. `empty` while there is nothing to show (no layout space). The bar's entry slots and its node popouts both go through it; an indicator's `popout` names a view id (a `.qml` file still works for a node not moved yet).

**`design@1`, the view API (`shell/designs/design@1.toml`, the list the check reads):** tokens `Look` (spacing, sizes, type, radii, motion), `Theme` (colour roles); blocks `Label`, `Icon`, `IconButton`, `Button`, `Switch` (toggle), `Slider`, `ListRow` (row), `StyledListView` (list), `StyledFlickable`, `Surface`, `Card`, `Chip`, `Pill`, `Ring`, `Segmented`, `Field` (minimal's `blocks/`, less its window and frame helpers). Minimal implements it as `Spectra.Design` (still re-exports of its folders: a subset would load second copies of the singletons). **Extras:** everything else of minimal a view may use (the radio rows: `NetItem`, `NetModel`, `WifiCurrent`, `RadioHeader`, `AirplaneRow`, `Sweep`, `SectionLabel`, `EmptyNote`, `SettingsLink`, `DeviceItem`, …; the bar's top-level pieces) is `design.minimal.*`, imported as `Spectra.Design.Minimal`. **The check** (graph test): a node's view and the node files it uses may name only design@1 types, its own files, Qt/Quickshell types and contracts; a minimal type outside design@1 needs `extras = ["minimal"]` and the `Spectra.Design.Minimal` import; a shell internal (`Daemon`, `Router`, `Paths`…) is never allowed; a fallback must use no extras. Additions to the list are design@1 minors; a reshaped block is `@2`.

**How each bar part moves (phase 2 unless marked):**
| Part | Becomes | Path |
|---|---|---|
| clock | node `clock`, view `clock` (bar), reads the wall clock via `Spectra.now` | **phase 1** |
| workspaces | node `workspaces`: a QML adapter over Quickshell.Hyprland publishing `workspaces@1` (ids, monitors, active, special, window classes; never titles), view `workspaces` with minimal extras (its shapes) | view + contract |
| tray | node `tray`: adapter over SystemTray publishing `tray@1` (items, menus as commands), view `tray`; `tray:<group>` = the view with `arg = "<group>"` (an id `view:arg`) | view + contract |
| modes pill | node `modes`: the daemon's modes as `modes@1` (a Rust node over the mode state), view `modes` | view + contract |
| weather | node `weather` (Rust, over the weather feature) as an `indicator@1` item | data |
| audio, wifi, battery, brightness, bluetooth | indicators (197), the design draws them (`BarIndicator`) | data, done or building |
| status pill, group pills | the design's: a group in the layout (`["wifi", "bluetooth", "battery"]` as one array item) is drawn as one pill; `status` stays an alias of that group | layout |
| privacy, sharing chip | the privacy node (`privacy@1`, order step 4) with views | view |
| home, connect, nextcloud | the apps as nodes (step 4) with views | view |
| custom:, plugin: | user nodes (184 becomes nodes, step 4); until then the bar keeps them | later |
| spacer | the design's layout keyword, not a node | layout |
| popouts | the design's host (BarPopout over the shared popout helper, FocusGrab); content = views that fit `popout` | phase 1 for node popouts |

**Layout config (phase 2):**
```toml
[designs.minimal.layout]
bar = ["workspaces", "spacer", "privacy", ["wifi", "bluetooth", "battery"], "audio", "clock"]
[[designs.minimal.layout.monitors]]
match = "DP-1"
bar = ["workspaces", "spacer", "clock"]
```
A design names its slots (minimal: `bar`; later `lock`, `osd`); ids are view or indicator ids, `spacer`, or a group array. **Migration:** nothing is rewritten. `[bar] entries` and `[[bar.monitors]] entries` stay minimal's `bar` slot when `[designs.minimal.layout] bar` is unset (the new key wins when both are set; `spectra config check` says so); another design starts from its default. Item tables stay `[bar.<id>]` (the host's `cfg` for that id, config@1 for nodes). The Rust check of entries (`known_entry`) accepts any id; the shell warns once for an id nothing fills.

**198 Open, resolved:**
- Layout shape and migration: above.
- Views run in the host's qs only (above).
- The shared surface helpers live in `shell/platform/` (FocusGrab today; the popout helper and layer windows per monitor move there in phase 2), not a node: they are QML a design calls, not data.
- A design overrides a view by id with `designs/<name>/views/<id>.qml` (phase 2): the view host looks there first.

**Next phase needs:** the layout config (Rust types, options, migration alias, the relaxed entry check); `workspaces@1`, `tray@1`, `modes@1` with fakes and nodes, their views moved out of minimal with the gallery's overrides as pinned states; BarContent's switch reduced to indicator → `BarIndicator`, view → `ViewSlot`, group, spacer; the design override folder; the popout helper in `platform/`. (The battery and Bluetooth popouts became views on the stack, below; brightness has no popout: the OSD reads `brightness@1`.)

**Phase 1 built** on `spaces` (2026-12-31), not yet tried live: `[[views]]` and `process = "none"` in node.toml, `views@1` served by the router, `shell/platform/ViewSlot.qml` (the bar's entries and node popouts), `shell/designs/design@1.toml` with the check (`contracts/design.rs`, in the graph test), `Spectra.Design` = design@1, `Spectra.Design.Minimal` = minimal's radio rows, the clock as `nodes/clock` (BarClock gone), the Wi-Fi popout (`wifi-popout`, minimal extras) and the mixer (`audio-mixer`) as views. Gallery renders unchanged (pixel-compared).

**Settled while building phase 1 (inferred, 2026-12-31; overrule any):**
- **The time for views is `Spectra.now`** (the plugin api, 184), not a design@1 token: it is the shell's data, already the bar's time (wall clock every second, the gallery's fixed time). A view may import `Spectra` besides `Spectra.Design` and `Spectra.Contracts`.
- **Shipped views stand in while the router is absent** (`shell/contracts/views.js`, generated): the clock stays through a daemon restart and the gallery needs no pinning; a user's node's views need the router.
- **Data before views:** a bar entry that is both an indicator id and a view id shows the indicator.
- ~~**`Spectra.Design` stays re-exports** of minimal's folders (a subset would load second singletons), so the check, not the import, enforces design@1; the radio rows moved out to `Spectra.Design.Minimal`. A node popout the battery, brightness or Bluetooth branches add that uses them needs the import and `extras = ["minimal"]` when it becomes a view.~~ **Superseded by 199:** `Spectra.Design` exports exactly design@1, from generated qmldirs that point at the shell's own files (no second singletons).
- **The running design is a constant (`minimal`)** in ViewSlot until a second design exists.
- **`popout` may still name a `.qml` file** of its node, so the leaves building now keep working; a node file loaded that way is not checked against design@1.

**Stacked on the leaves (inferred, 2026-12-31; overrule any):** `spaces` sits on `popout-reliable`, `battery`, `brightness` and `bluetooth`. The battery and Bluetooth popouts are views (`power-popout`, `bluetooth-popout`, `extras = ["minimal"]`) and import `Spectra.Design.Minimal`, which now also re-exports minimal's battery folder and the shell's `modules/power` (`Battery`, the glyph and level rules the popout shares with the lock). Every indicator's `popout` names a view now; none names a file.
- **Flaw:** `modules/power` is shell data, not a design's: it rides along as a minimal extra until the battery rules live in `power@1` (or design@1 gets a battery token).

## Phase 2: layout (inferred, 2027-01-01; overrule any)
Built on `layout`, not yet tried live.
- **Layout config:** `[designs.minimal.layout] bar` and `[[designs.minimal.layout.monitors]]` (`match`, `bar`) as in the Plan (Rust: `crates/bar/src/layout.rs`, the top-level `[designs]`; a struct per design, so an unknown design name is an error). The daemon resolves it into the bar it already publishes: `entries` (flat) plus a new `groups` field (`[first, last]` indices). Per monitor the layout's monitor list wins, then the layout's `bar`, then the old `entries`; the rest of an old `[[bar.monitors]]` table (position, corners, item tables) still applies.
- **Groups in the old keys too:** `[bar] entries` and `[[bar.monitors]] entries` take the same items (strings or arrays), so the migration is a copy.
- **The entry check:** any id; only empty ids, empty groups and `spacer` in a group are errors. `custom:`/`plugin:` and `tray:<group>` naming nothing are no longer dropped with a config warning; the shell warns once (`bar: nothing fills the entry "<id>"`, 5 s after load so providers can publish) and the entry takes no space (before: an unknown id that slipped through took a gap).
- **Both set:** a config warning (`spectra config check`, `config_warnings`), never an error.
- **Layout groups:** one pill with two shown items at least (like the status group); a layout group breaks a status run; `status` stays the alias it was.
- **BarContent:** four ways in (spacer, indicator, view, nothing) behind the design's own entries (`special()`: workspaces, tray, modes, status/wifi/bluetooth, privacy, sharing, home, connect, nextcloud, custom:, plugin:) until they are nodes; `audio`, `battery` and `weather` take the generic indicator path. The view case follows the tray branch's rule: `<view>:<arg>` (`tray:chat` → view `tray`, `arg = "chat"`, its cfg `[bar.tray]`; ViewSlot parses it and sets `arg` only when there is one); ViewSlot also sets `monitor` (the bar's screen) on a view that declares it. The workspaces, tray and modes branches delete their `special()` line. The popout helper keeps every popout kind (the tray branch's generic `view` kind included): PopoutState does not look at kinds.
- **Weather:** the `weather` node (Rust, `crates/weather/src/node/`, follows `WeatherInfo` on the bus), one item `weather` with a new optional indicator@1 field `look` (a hint: `value` = glyph over label); minimal draws `value` as BarWeather did (a pill, tertiary glyph, dimmed when stale = tone `off`). BarWeather is gone. The gallery's Bar page adds indicator@1's `weather` fake; a test keeps the fake equal to the node's item.
- **Design views:** `shell/designs/<name>/views/<id>.qml` replaces view `<id>` under that design; `tools/contracts/gen` lists them in `shell/contracts/views.js` (`overrides`), ViewSlot looks there first. The check (graph test, `contracts/overrides.rs`): a view with that id exists, the file declares `cfg` and `popouts`, imports Spectra.* only, uses design@1, its own design's extras (imported), never shell internals. Probe: `tools/view-override-test` (a flake check).
- **Popout helper:** `shell/platform/PopoutState.qml` (was minimal's BarPopoutState: hover, close delay, pin, keep) and `shell/platform/AnchoredPopout.qml` (the layer window, mask, keyboard focus and FocusGrab, mapped while open or moving). Minimal's `BarPopoutState` is a `PopoutState`; `BarPopout` is minimal's frame on `AnchoredPopout`, unchanged in behaviour.
- **Flaw:** indicator@1's `look` puts a drawing hint into data; a design may ignore it, but a second design will want its own names.
- **Flaw:** the gallery's Bar page still passes indicator@1 as a BarContent override (`indicators`), now with the fake's weather, not a pinned router state.
## Phase 2: workspaces (inferred, 2027-01-01; overrule any)
Built on `workspaces`, not yet tried live by you (the nested live test passes).
- **`workspaces@1`:** `monitors` (`name`, `active`, `special` = the open special's bare name, `focused`) and `workspaces` (`id`, `name`, `monitor`, `special`, `urgent`, `windows` = `{app, icon, focused}` in opening order); commands `focus(monitor, id)`, `scroll(monitor, steps)`, `toggle_special(monitor, name)`. Raw compositor data, not the bar's slots: `shown`/`per_monitor` differ per bar, so the view derives its slots (`nodes/workspaces/slots.js`). No titles (009; a test pins a window's three fields); app classes and glyphs were already the bar's. `urgent` is new and unused so far.
- **Provider: a QML adapter node** over `Quickshell.Hyprland`, not the Rust `crates/hyprland`: the bar's handling (the `Toplevels` grouping that works around Quickshell's stale lists, `activespecial` tracking, glyphs from desktop entries and the shell's own window titles) lives in qs, and a glyph needs `DesktopEntries`; a Rust provider would redo all of it and still need qs for the glyphs. The node imports `qs.modules.bar` (`Toplevels`, `Specials`, `AppSymbols`, shared with the OSD and the plugin api).
- **Latency:** measured on the nested Hyprland (`tools/workspaces-live-test`, a probe node in the same qs against Quickshell's own monitor binding, i.e. the old path): median 2-3 ms, max 6-7 ms over 20 switches. Within a frame; no fast path needed.
- **The wheel** (new, asked for): one `scroll` per notch over the workspaces, `[bar.workspaces] scroll = true` by default.
- **View@1 gains `monitor`:** ViewSlot passes the host's monitor to a view whose root declares `monitor` (a minor: other views are untouched). BarContent passes `monitorName`.
- **Shared-workspace marks** come from `Sharing.marksFor(monitor, workspaces)`; `shell/modules/sharing` rides along as a minimal extra (`Spectra.Design.Minimal`), like `modules/power`. **Flaw:** sharing is shell data, not a design's; it moves to `privacy@1` (order step 4). Resolved in phase 3 (privacy, below).
- **Gallery:** overrides gone. `Workspaces`/`WorkspacesActive` draw the view with contract states (`shown`, `span` for the held slide); bar pages pin `workspaces@1` (`PinWorkspaces`, the `desk` fake); pages whose cases differ give each case its own monitor in one pinned state (`FakeWorkspaces.on`), and ShareIndicator's marks per case come from `Sharing.fakeMarks` (per monitor). **Changed render:** the Workspaces page's special-workspace boards had a workspace 4 marked used without a window; a state cannot say that, so it has a terminal now (one symbol row more). Everything else pixel-identical.
- **Removed:** `BarWorkspaces`, `BarWsSlots`, `BarWsSpecials`, `modules/bar/Workspaces.qml`, `wsShape.js` (now `slots.js`), `Specials.glyph` (now `slots.js`). The displays-test probes run the node and `slots.js`.
- **Open:** a second design needs its own workspaces view or a fallback (none yet: the view uses minimal's pills); the OSD still reads `Specials` directly instead of workspaces@1.
## Phase 2: tray (inferred, 2027-01-01; overrule any)

**Built:** `tray@1` and `nodes/tray` (a QML adapter over SystemTray) with two views, `tray` (the bar entry) and `tray-menu` (the item's menu, a popout); BarTray, BarTrayMenu, BarTrayFooter, TrayIconImage and `modules/bar`'s Tray, TrayPlacement and MenuSymbols are gone from minimal and the shell.

- **`tray@1`:** items (`key`, `id`, `title`, `icon`, `status`, `hasMenu`, `onlyMenu`, `categories`) and `placed` (groups set by hand); commands `activate`, `secondary`, `scroll`, `place`, `forget`. The node owns `tray-groups.json`.
- **Grouping is the view's**, from the contract's data and its `cfg`: the config is per monitor, so one published grouping could not serve every bar.
- **No tooltip** (the Plan's list had one): nothing draws it, and apps put track titles, file and account names there, which would then pass the daemon. The title is published (the app's name by the SNI spec, used for names and group matching).
- **Menus stay in qs:** the `tray-menu` view reads the item's DBusMenu from Quickshell's tray item (same qs as the node, found by `key`). Through the contract a menu would mean opening every item's menu to publish a tree, sending it (and its file and account names) through the daemon, and rebuilding Quickshell's submenu loading. So there is no "open menu" command: opening is the host's popout.
- **An argument for views:** a view id `<id>:<arg>`; `ViewSlot` gives the view `arg` (a host may set it too). `cfg` is the id's table. For the `layout` agent: an entry's table and fit are looked up by the part before `:`.
- **A popout any view can ask for:** `popouts.hover/pin("view", key, {view, arg, cfg}, y)`; the bar's popout loads it through `ViewSlot`.
- **Extras:** both views use minimal's tinted icon and motion (`extras = ["minimal"]`).

**Flaws:**
- The tray now needs the router: none while the daemon is down.
- The menu view reads Quickshell directly, so a Rust tray backend would have to give it menus another way (`tray@2`, or a menu contract).
- A popout's `cfg` is the one at the time it opened.
- `title` still reaches the daemon; an app that puts something private there would leak it into the router's state.
## Phase 2: modes (inferred, 2027-01-01; overrule any)
Built on `modes`: `modes@1`, the `modes` node (`crates/rules/src/node.rs` beside the engine; the engine is in `crates/rules`, not `crates/core`) and its view `modes` (`ModesPill.qml`), in place of minimal's `BarModes`.
- **`modes@1`:** every mode but the hidden helpers: `name`, `on`, `setting` (`auto`/`on`/`off`), `switchable`, `reason` (words, with the rule's name when a rule forced it); `set { mode, setting }` is `spectra mode`, refused for an unknown mode or `locked`. Label and icon are left out until something draws them (a minor).
- **The engine publishes `ModeStatesChanged`** when any of that changes; `state.modes` (v1) is unchanged and everything else still reads it.
- **`host`:** a view that declares `property var host` gets what the host says about itself (`ViewSlot.host`). The bar gives `shareLook` and `shareChip` (a `sharing` or `privacy` entry shows the chip). Not `cfg`: that is the user's layout table.
- **The share chip** is a minimal extra (`Spectra.Design.Minimal` re-exports `designs/minimal/sharing`), so the view is minimal's only; no fallback file yet.
- **Without a provider the pill shows the daemon's modes** (`Spectra.modes`): the bar's end chip is off whenever the layout has `modes`, so a node that failed would otherwise hide a share.
- **Flaw:** the chip itself and the decision whether the bar needs one elsewhere still read v1 state in `BarContent`.

**Phase 2 stacked (inferred, 2027-01-01; overrule any):** the four parts sit in the order layout, workspaces, tray, modes. BarContent's `special()` keeps only minimal's own entries (status/wifi/bluetooth, privacy, sharing, home, connect, nextcloud, `custom:`, `plugin:`); workspaces, tray and modes take the one path for views. `ViewSlot` passes `arg` (from `<id>:<arg>`), `monitor` and `host`, each only to a view that declares it. The design check counts minimal's `motion` and both `sharing` folders as extras; minimal's motion types reach views through `Spectra.Design` (minimal's qmldir), so `Spectra.Design.Minimal` has no motion import. The gallery's pins (`FakeTray`, `FakeWorkspaces`, modes@1) merge into `Router.pinned`.

## Phase 3: OSD (inferred, 2027-01-01; overrule any)
Built on `osd`, not yet tried live by you. Settles 197's open item: the OSD is a host with a `level@1` slot.
- **`level@1`** (`many`): `{levels: [{id, icon, value, off, toggles, label, monitor, steps, tone}]}`; commands `set {id, value}`, `step {id, dir}` (one wheel notch), `toggle {id}`; event `show {id}`. `value` is 0 to 1 (a volume above 100 % goes above 1); `monitor` is the screen a level belongs to; `steps` marks a level in steps (no percentage on the ring); `tone` is `primary`, `secondary` or `tertiary`.
- **Providers:** the audio node (`volume`, `mic`; only while ready) and the brightness node (`brightness:<port>` per monitor, `keyboard`); `audio@1` and `brightness@1` are unchanged.
- **Who says `show`:** the provider, when a value changes (also by another tool), not for one that just appeared or became the default (1 s), and for a volume key that cannot move the value. The state goes out before the event.
- **The slot:** `[designs.minimal.layout] osd`, else `[osd] entries` (both set: a config warning). The new key takes any id; `[osd] entries` stays checked against the four. An entry takes the levels `x` and `x:<arg>`; of several screens it shows the one changed last, else this screen's. No per-monitor `osd` slot.
- **Keys:** the volume keys moved to the audio node (`VolumeKeys.qml`); the brightness node is Rust, so the light keys are `shell/modules/brightness/LightKeys.qml`, registered by `shell.qml` for any design.
- **Flaws:** a screen's name and the wheel's optimistic 5 % for a screen's level are still the OSD's; an absent provider's level just takes no space, also for an id nothing fills (no warning).
- **Open:** a per-monitor slot; another design's OSD host.

## Phase 3: app entries (inferred, 2027-01-01; overrule any)
Built on `appentries`, not yet tried live by you.
- **`home`, `connect`, `nextcloud` are nodes with views**, `process = "none"`, no contract: each ships a bar view (`home`, `connect`, `nextcloud`) and a popout view (`<id>-popout`), all `extras = ["minimal"]`.
- **Views, not `indicator@1` items:** an item would pass the router and the daemon. Home's temperature is Home Assistant data and Nextcloud's sync is read from its service in qs, so neither may; connect's glyph (two dots, count badge, two looks) is more than indicator@1 says, and indicator@1 grows for no second consumer.
- **The views wrap the components that were there** (minimal's extras; home's stay in the home repo). `shell/designs/minimal/extras.toml` lists the seven they use (`AppConnectEntry`, `HomeBarEntry`, `HomePopoutContent`, `ConnectBarEntry`, `ConnectPopoutContent`, `NextcloudEntry`, `NextcloudCard`), not whole folders (199).
- **Popouts** are the generic `view` kind. Home's package entry still asks by kind, so its view hands it a stand-in popout state. The launcher's device row is heard by the connect entry itself (`monitor`), no longer by Bar.qml.
- **View@1 gains `grouped`:** set on a view that declares it (inside a group's pill), not part of `host`, which would tie every view to the grouping.
- **BarContent** is under 300 lines: the entry lookup, the indicator entry and the unfilled entry are in `designs/minimal/bar/`.
- **Flaw:** both app views are minimal's only; another design needs its own views (no contract to draw them from).
- **Flaw:** the home repo's entry keeps asking for the popout kind `home`; the stand-in goes once it names a view.

## Phase 3: privacy (inferred, 2027-01-01; overrule any)
Built on `privacy`, not yet tried live by you (the nested live test passes).
- **`privacy@1`** (single; `nodes/privacy`, a QML node): `sharing`, `shown` (something shown during the share), `hidden` (the groups `[privacy.share]` and this share's overrides hide now; none outside a share), `micApps`, `micBlocked`, `cameraApps`, `marks` (per monitor: `mark`, workspace `ids`, `specials`); command `set_mic_blocked`; events `started`/`stopped` `{what: share|mic|camera, apps}`. App names only (009). What is shared in detail (monitors, regions, windows) and the per-group items stay out until the cards move (only fields a consumer uses).
- **Provider: a bridge in qs**, over the shell's own `Sharing` and `Privacy` singletons and `Daemon.state` (`share_privacy`, `camera`): detection stays in `crates/sharing`, share privacy in `crates/rules`, the mic block in `modules/privacy` (its PersistentProperties survive a reload; a node object would not). **Flaw:** daemon-side consumers see `privacy@1` absent until qs runs; a Rust half later takes the daemon's parts. The mic list stays on PipeWire directly: `audio@1` streams carry neither the link state nor the capture/monitor properties that tell recording apart.
- **The marks** come from Hyprland in the privacy node, not from `workspaces@1`: the workspaces node needs `privacy@1`, so the other way would be a cycle. `Spectra.Design.Minimal` no longer re-exports `modules/sharing` (198's flaw gone); `extras.toml` lists `privacy/PrivacyGlyph` instead and no shell module (199).
- **The views:** `privacy` (`PrivacyBar.qml`, was minimal's `PrivacyEntry`) and `sharing` (`SharingBar.qml`, minimal's `SharingChip`); `special()` keeps only status, `custom:` and `plugin:` (home, connect and nextcloud are nodes too, app entries above). `host` gains `shareAt` (`barShare.js`: `sharing`, `privacy`, `modes`, `end` or none) in place of `shareChip`. The cards (`privacy`, `sharing` popout kinds) still read the singletons.
- **Fakes per view:** `ViewSlot.fakes` ({contract: scenario}; `BarContent.viewFakes`) goes at creation to a view that reads one of those contracts; a consumer's own `fake` now wins over `Router.pinned`. The gallery's privacy cases are `privacy@1` scenarios (`idle`, `mic`, `blocked`, `blocked-used`, `camera-mic`, `share`); `PinPrivacy` pins what the page's daemon state gives (`FakePrivacy`, the node's `derive.js`) or a page's own state (ShareIndicator's marks per monitor). `privacyFake` and `Sharing.fakeMarks` are gone.
- **Split as touched** (300-line rule): BarContent (`BarShape` and `barShare.js` beside the app entries' pieces in `designs/minimal/bar/`), WorkspacesBar (`WsMarks`, `WsActivePill`, `WsInline`, `geometry.js`).
- **Live test:** `tools/privacy-live-test` (the audio test's harness): a recording node on the private PipeWire, the mic glyph's click muting the source, `spectra mode sharing on` (chip in the pill, marks per monitor), `spectra privacy show|hide music` (the dot), the events, `spectra graph`. A workspace share (and so a workspace id in `marks`) cannot be made there without xdph; the gallery covers its drawing.
