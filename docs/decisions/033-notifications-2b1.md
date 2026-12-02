# 033 Notifications, part 1 (milestone 2b-1)
Status: done · Source: you + inferred

**Decision:** The daemon module `notifications` is the D-Bus notification server (026). 2b-1 delivers: server, popups, saved history, and **popups hidden while SHARING**.

**Behavior (copied from Caelestia, you like it):**
- Popups appear **top-right on every monitor**.
- Default timeout 5s. App-given timeouts are respected; `0` = stays until dismissed.
- Popups still show over fullscreen apps.
- Clicking a popup runs its default action.

**Coexistence:** `[notifications] enable = false` by default, so a running spectra daemon never fights Caelestia. For tests: stop Caelestia, then enable.

**If the D-Bus name is taken** (Caelestia/mako running): log it and stay idle. Never kill the daemon over it.

**History:**
- Saved to `$XDG_STATE_HOME/spectra/notifications.json` (cap 500).
- `transient` notifications are never stored.
- `replaces_id` updates the entry in place.
- View: `spectra history` (CLI). **A real history UI is required later** (you) → 2b-2.

**SHARING:** popups hide **the moment a share starts** (raw, undebounced; you, 2026-10-23), and stay hidden until SHARING is fully off (the hide delay after the share stops). Everything is still stored. With only one mode affecting popups, the mode-conflict rule (020) is still not needed.

**Protocol (additive, v1):**
- `state.popups` = currently visible popups, kept small.
- New client messages: `dismiss`, `invoke`, `history`, `clear`.
- New server reply: `history`.

**Not in 2b-1:**
- Per-app rules (027) and the history panel → 2b-2.
- **Raw images (`image-data`)**: later, but needed at some point (you). Only icon names and `image-path` are passed through for now.
- Inline replies.

**Flaws:**
- Body markup is shown as plain text in the minimal design.
- History lives in the daemon. A crash loses popups shown since the last save (writes are debounced ~1s).
- Every monitor shows the same popups. Dismissing one dismisses it everywhere (same as Caelestia).
- **Slow picker gap:** if a window picker sits idle longer than `hide_delay_ms` (2s) between preview and real share (your window share: 4s), popups can show again in that gap. Raise `[sharing] hide_delay_ms` if that matters.

**Result (2026-10-23):** all acceptance checks pass: popups on every monitor, timeout, sticky, actions, replace, over fullscreen, hidden while sharing, history survives restart.
