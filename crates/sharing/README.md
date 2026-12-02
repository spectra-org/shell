# spectra-sharing

Screen-share tracking for the daemon: which monitors, workspaces, windows or regions are being shared right now, debounced into the sharing mode. The shell uses it for the share indicator (chip, tab, bar, frame) and every privacy rule that hides things while you share.

## How it works now
- Input: `screencastv2` events from `crates/hyprland` (monitor, region, workspace, window by address; never titles), `ShareStreams` from the portal watch, `OwnCapture` notices, monitor roles. Output: `SharingChanged` (`state.sharing`), `ShareExposure` (which monitors a share exposes, `held` while the privacy hold lasts), and the sharing mode through `spectra_core::modes`.
- Debounce: a share shows after `[sharing] show_delay_ms` (default 2000) and hides after all shares are off for `hide_delay_ms` (default 2000), which bridges the picker preview's flicker. While sharing, a changed share set publishes at once.
- A Hyprland "stop" is not an end: Hyprland 0.57 says stopped after 500 ms without frames. After a stop the portal watch (`portal/`) counts xdg-desktop-portal-hyprland's `Video/Source` streams with `pw-dump` (read-only; into an unlinked file read once it exits, not a pipe), again every second while a stream is left, until the next start; the share ends only when its stream is gone. No stream left: no further count (146).
- Own captures (screenshots, the lock's snapshot, the share picker's thumbnails) announce themselves with `OwnCapture` first and never count as a share.
- Region shares are kept apart from monitor shares (Vesktop runs both on one monitor); a region's box is unknown (Hyprland sends only the monitor).
- Window shares: the window's address (matched from its title inside `crates/hyprland`) plus its rounding, rounding_power and border (`getprop`), for the frame.
- Indicator config lives in the core model (`ShareIndicator`, `[sharing.indicator]`: look chip/tab/bar/none, monitors, frame, frame_monitors, workspace_mark); this crate publishes it as `state.sharing_indicator`, a `monitors` list resolved (roles, `desc:`, connectors) to connected names again whenever monitors or roles change; `[sharing]` itself is read by `crates/spectra/src/config.rs`; `[sharing.picker]` by `crates/share-picker`.
- `SPECTRA_SHARE_DEBUG=1` (daemon and qs): one `share-debug:` line per event, stream count and change, with ms since start; targets only, never titles.
- Shell: `shell/modules/sharing/` (data, `scope.js`, `frame.js`), `shell/designs/minimal/sharing/` (chip, card, tab, frame).
- Share privacy in the shell (130, PV1): the card lists `state.share_privacy` under "Hidden from this share" (`SharingPrivacy`, a row each: switch on = hidden, yellow "Shown for this share", locked rows "set in config", disabled with a "Starting" note during the hold), Show all · Hide all, Back to config once changed; it sends `privacy_override` (`source` card or key). The chip's dot turns yellow while something is shown (PB1).
- The global `spectra:sharePrivacy` pins the card on the focused monitor's bar (only where the chip shows; again closes) with the keyboard: `1`–`6` flip the nth live item, `A` show all, `H` hide all, `R` back to config, `Esc` close; Tab/Space on the switches. Gallery page `SharePrivacy`.
- History: decisions 009 (detect via the Hyprland screencast event), 010 (share privacy), 029 (sharing mode; its strip replaced by 101), 101 (the chip, frame, workspace mark, stream counting) (docs/decisions/).

## Files
- `src/lib.rs`: config, the debounced state and publishing; `src/feature.rs`: the daemon feature (tracker + portal watch)
- `src/track.rs`: the running shares by target
- `src/portal/`: `pw_dump` adapter (counts xdph streams), the watch loop
- `src/debug.rs`: `SPECTRA_SHARE_DEBUG`
- `tests/fixtures/pw-dump-sharing.json`: a recorded pw-dump
- `shell/modules/sharing/`, `shell/designs/minimal/sharing/`; `tools/share-test/` (scope rules); gallery page `ShareIndicator`
