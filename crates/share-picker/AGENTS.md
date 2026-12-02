# share-picker: notes for agents
Read the root AGENTS.md first; this file adds the rules for share-picker. Tier: experimental.

## Rules
- Its own binary, not a daemon feature: xdph runs it, the daemon never does. Depends on `spectra-qsapp` (kit) only among Spectra crates.
- Privacy (009): window titles from xdph's lists reach only the picker's own qs process and its screen; this binary reads ids, the log holds kinds and ids, never titles. Never send titles to the shell or the daemon.
- It must always end with one answer or a cancel (xdph has no limit and blocks meanwhile): keep the timeout, the fallback and the dies-with-us link of the qs process.
- Thumbnails only after the daemon took `own_capture` (or with no daemon), so a picker never counts as a share.
- Live checks in a nested Hyprland only; never restart or configure the user's real xdph or edit their xdph.conf (give them the line).

## Gotchas
- `focus.rs` asks Hyprland's socket directly for the focused monitor (Quickshell's `focusedMonitor` is unset in a fresh process); the one Hyprland access outside `crates/hyprland`.
- It reads `config.toml` itself (`SPECTRA_CONFIG`, else XDG config); the daemon only validates `[sharing.picker]`. A broken config still opens the picker with defaults.
- `section = "region"` starts in the SR1 overlay; Esc goes back to the sheet.
- The 101 frame does not know the picked region or window yet (123 step 5, not built).

## Live test
1. `nix develop -c cargo test -p spectra-share-picker -p spectra-hyprland`; `nix develop -c tools/share-picker-test/run.sh` (xdph.js, picker.js off-screen).
2. Gallery: `nix develop -c tools/gallery/render.sh <out> all SharePicker`.
3. Hand run in a nested Hyprland (root AGENTS.md rules): set `XDPH_OUTPUT_SHARING_LIST` (`<len>:<name>:<x>:<y>:<w>:<h>;`), `XDPH_WINDOW_SHARING_LIST`, `XDPH_WORKSPACE_SHARING_LIST_V3`, a temp `XDG_STATE_HOME`, run the binary; the selection is printed.
Details: docs/running.md (share picker).
