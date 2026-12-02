# 024 First milestone: thin path
Status: done · Source: you

**Decision:** First build one thin path through the whole architecture, not a usable feature.

**Scope:**
- Rust daemon: event bus + modes + IPC to shell
- Module `gaming`: detects game on screen (008) → emits event
- Module `stats`: CPU/GPU/RAM readings
- Mode `GAMING`: on → stats panel on the other monitor
- Design `minimal`: deliberately ugly, just enough to show mode + stats
- Manual mode switch: `spectra mode gaming` (CLI)

**Done when:**
- Put a game on screen → GAMING within ~1s → stats appear on the other monitor
- Glance at monitor 2 → stays GAMING
- Close game → stats disappear
- `spectra mode gaming` works with no game running
- Shell restart → daemon keeps state; shell shows it again
- Idle CPU ~0% (stats polling only while shown, ≥ 1–2s)

**Proves:** 007 daemon split, 017 IPC, 023 module borders and event bus, 021 design split, 020 modes.

**Cut on purpose:**
- **"Notifications off"**: needs a full notification server, too big for a thin path. It's the second milestone.
- The LCARS design's visuals, bar, launcher.

**Flaws:**
- **Stats monitor (decided):** default = the monitor **right of the game's monitor** (by layout position). Override: `[stats] monitor = "DP-2"` in config.toml.
  - Stats share the comms monitor with calls: stats reserve space, never cover the call (025).
  - Rightmost monitor → fallback to the monitor on the left (accepted).
  - Flaw: if the override names the game's own monitor, fall back to the default rule.
  - Your layout: DP-2 (left) · DP-1 (ultrawide, middle) · DP-3 (right). Game on DP-1 → stats on DP-3. Game on DP-3 → fallback DP-1.
- **Single monitor:** deferred. Fallback decided later.
- Steam check done (008).
- Two modules is the minimum to prove modules don't import each other. With one, the bus is untested.

**Result (2026-10-23, branch `thin-path`):** all "done when" checks pass on your machine.
- Space Engineers 2 on DP-1 → GAMING, stats on DP-3; stays while on DP-3; gone when closed.
- Daemon restart and shell restart both recover.
- Idle CPU 0.0%, ~10 MB RAM.

**Learned:**
- Dev-shell nixpkgs must match the system's, or `qs` can't load the GPU driver (see 018).
- Quickshell `Socket` can't retry after a failed connect, so the shell recreates it on every attempt.
