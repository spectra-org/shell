# 053 Caelestia's shortcuts as a second name
Status: done · Source: you + inferred

**Decision:** Besides its own `spectra:*` globals, the shell can answer Caelestia's Hyprland globals, so a Hyprland config made for Caelestia works with spectra unchanged (you: "easier to test and use this thing while building without changing my hyprland config").

**Mapping** (the ones your configuration binds):
- `caelestia:launcher` → toggle the launcher (035).
- `caelestia:lock` → lock (038).
- `caelestia:screenshot` → the screenshot picker (044).
- `caelestia:brightnessUp` / `caelestia:brightnessDown` → brightness on the focused monitor (041).
- `caelestia:launcherInterrupt` → cancels a SUPER tap in progress (140; before: nothing).

**Config (inferred):** `[compat] caelestia_shortcuts = false` (default). Off by default: two shells answering the same global would both react (you only run one at a time, 015, but others may not). Read at daemon start like the other keys; the shell registers the `caelestia` globals only while it is on.

**Flaws:**
- **Only globals:** your binds that run the `caelestia` command (`caelestia record`, `caelestia shell drawers toggle sidebar`, `caelestia shell -d`) still need Caelestia's CLI. A `caelestia` command shim that forwards to `spectra` would cover them; not now. SUPER + N (`caelestia shell drawers toggle sidebar`) therefore does not open the history (you, 2026-11-19: leave it for now). Ways later: redirect Quickshell's by-path lookup (a hack), the shim via home-manager, or a one-line bind change.
- **Running both shells** with this on: both answer the key. Your CTRL + SUPER + BACKSPACE runs `caelestia shell -d`, which starts Caelestia next to spectra.
- **Only the globals you use** are mapped; Caelestia has more (media, dashboard, session).

**Open:**
- none.

**Later:** more of Caelestia's globals (media keys, session menu) as spectra gets those features; the command shim.

**Built:**
- `[compat]` is a tiny struct in `crates/spectra/src/config.rs` (`deny_unknown_fields`), not a crate; the daemon publishes it as `CompatChanged` and `state.compat` (core `CompatInfo`).
- Shell: `shell/modules/compat/CaelestiaShortcuts.qml` (singleton, referenced from the design's `Component.onCompleted`). A LazyLoader registers the `caelestia` shortcuts only while `Daemon.state.compat.caelestia_shortcuts` is true; with no daemon state they are not registered. Each calls what the matching `spectra:` global calls.
