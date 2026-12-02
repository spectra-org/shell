# 064 Bar: special workspaces as glyphs, every idea combinable
Status: done · Source: you ("like them all combinable, sp5 as default for now") + inferred

**Decision:** The bar shows Hyprland's special workspaces (scratchpads) as glyphs instead of today's cut-off text pill (036, 048). Mockups: `docs/designs/mockups/SpecialWorkspaces.dc.html` (SP0–SP4) and `SpecialWorkspaces2.dc.html` (SP5–SP9). You liked SP1, SP3 and SP4 in round 1 and every round-2 idea; each one is its own key, and they combine.

**Config, `[bar.workspaces.special]`** (per-monitor via `[[bar.monitors]]`, like the rest of `workspaces`):
- `place = "pill"` (default, SP5: a second pill under the workspaces, same style) | `"inline"` (SP3/SP6: at the end of the workspace pill, after a thin line) | `"swap"` (SP4/SP7: while one is open, the workspaces shrink and fade and the special pill slides over them; while none is open, one small accent dot per special workspace in the workspace pill).
- `show = "all"` (default, SP5–SP9: every special workspace that exists) | `"open"` (SP1/SP3/SP4: only the open one; nothing while none is open).
- `when = "open"` (default; you: "only show up when the workspace is open, like Caelestia"): nothing about special workspaces shows while none is open on this bar's monitor (no twin pill, no inline part, no swap dots); once one is open, place/show/name/windows apply as above, so `show = "all"` lists them all with the open one highlighted | `"always"` (whenever any exist, as first built).
- `name = false` (default) | `true` (SP8: the open one stretches and shows its name, written upwards).
- `windows = false` (default) | `true` (SP9: the open one shows its windows' symbols under its glyph, like an active workspace in the dots/numbers looks).
- `icons = { magic = "auto_awesome", … }`: the glyph per special workspace name (Material Symbols). Built-in defaults like Caelestia's (inferred): special → star, communication/chat → forum, music → music_note, todo → checklist, sysmon → monitor_heart. Anything else: its first letter, upper case.

**Behaviour:**
- The open special workspace (on this bar's monitor) gets the active highlight in the tertiary accent. The normal active workspace turns quiet (surface tone) while a special workspace is open (inferred, as in every mockup).
- A click on a special glyph toggles that special workspace on this monitor (today the pill toggles the open one).
- "Exists" = Hyprland lists it (it has windows or is open). Order: by name (inferred).
- Changes slide and fade with the bar's motion values (inferred).

**Flaws:**
- **`all` takes room:** with many special workspaces the bar grows; there's no cap or scroll (inferred: none needed for a few).
- **First letters can clash** (two names starting with the same letter) until `icons` maps them.
- **`swap` hides the normal workspaces** while a special one is open; switching workspaces then needs a keybind or closing the special one first.

**Open:** none.

**Built (2026-11-20): rulings (inferred, overrule freely)**
- **Data:** `Workspaces.specials` (`shell/modules/bar/`) lists every workspace whose name starts with `special:`, matched by name (Hyprland 0.57 gives specials no id; Quickshell shows -1), sorted by name, each with its windows' symbols (same `AppSymbols` lookup as the dots/numbers looks, no titles). Specials are global, so every bar lists all of them; "open" is per monitor (`Specials.byMonitor`). The open one is listed even before Hyprland reports it.
- **Glyphs:** built-ins in `Specials.builtinIcons`: special → star, magic → auto_awesome (added: Hyprland's usual scratchpad name, as in the mockup), communication and chat → forum, music → music_note, todo → checklist, sysmon → monitor_heart. `icons` adds to and overrides them; else the first letter (bodyStrong). Defaults stay in the shell, so `icons` in the config never drops the built-ins.
- **Sizes:** a special cell is a workspace slot (`barWsSlot`), glyphs `barWsSymbol`, window rows `barWsRow`, pills padded `barWsGap`, the twin pill `space.sm` under the workspaces. New Look tokens: `barWsSpecialDot` (space.xs), `barWsSwapScale` 0.8, `barWsSwapOpacity` 0.4, `barWsNameRole` caption, `barWsDivider` (space.lg, hairline, outline).
- **Colours:** closed glyphs onSurfaceVariant (swap's pill: onTertiaryContainer on tertiaryContainer); the open one tertiary with onTertiary, its glyph filled. Quiet active: `surfaceColor("highest")` with onSurface content, unfilled symbols. In the merged looks that is the same tone as a run's background, so there the quiet pill all but disappears.
- **Name:** upper case, rotated to read upwards, between the glyph and the window symbols. No length cap: a long name makes a tall cell.
- **Motion:** the open highlight fades (SmallAnim/SmallColorAnim), the cell grows (SmallAnim, clipped, so the name slides out), swap's workspaces scale with SpatialAnim and fade with SmallAnim, its pill drops in from `space.lg` above (SpatialAnim) and fades. No add/remove animation for specials appearing or disappearing. Swap's pill has no ring in the bar colour (the mockup's box-shadow).
- **Swap dots** are not clickable (too small); they follow `show` (none with `show = "open"`) and only show with `when = "always"`.
- **Old pill:** the cut-off text pill is gone; `toggleSpecial(name)` takes a name (no name: the open one).
- **`when` (you, 2026-11-20, "like Caelestia"):** default `open`; `always` keeps the first build's behaviour. The twin pill and the inline part (line and glyphs) grow and fade in and out (SmallAnim on height and opacity, clipped); their gap to the workspaces is inside them, so the bar's other entries move smoothly instead of jumping. While one closes, the list shows the closed state as it fades (with `show = "open"` it is empty at once and just collapses).
