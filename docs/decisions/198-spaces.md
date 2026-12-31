# 198 Rendering spaces: designs provide hosts, slots take contracts, one path for native and user components
Status: accepted (you, 2026-12-31: "go") · Source: you (2026-12-31: rebuild the rendering spaces before moving more; "a strict way to add stuff to my bar and it must be the same way for native components and user defined ones"; "the bar itself should be a thing my design provides and another design could provide something completely different or similar"; per-design layout; specials become nodes: "Yes, all"; popouts: "shared code is nice to keep it consistent but it must be the design that decides this"; view API: "a stable api that is same across designs and each design implements its preferences over that but it must have some space to have stuff that is individual"; bar first) + inferred (names, shapes)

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
