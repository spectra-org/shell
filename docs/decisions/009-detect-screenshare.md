# 009 Detecting screen share
Status: done · Source: spike (Hyprland 0.56, 2026-10-23) + your acceptance

**Decision:** Listen for Hyprland's `screencastv2` event on the event socket (the `hyprland` crate already reads it). No polling, no PipeWire.

**Observed:**
```
screencastv2>>1,monitor,DP-1          share of a monitor starts
screencastv2>>0,monitor,DP-1          … stops
screencastv2>>1,window,<window title> share of a window
screencastv2>>1,region,DP-1           share of a region of a monitor
```

**Rules:**
- **2s delay both ways** (default). You tried "show instantly" on 2026-10-23 and preferred the 2s delay. Both are config: `[sharing] show_delay_ms = 2000`, `hide_delay_ms = 2000`. The delays hide the picker preview flicker (on ~0.5–1s → off → on).
- Use only **state + kind** (`monitor`/`region`/`window`) + monitor name. **Ignore window titles**: they're private and unstable.
- `region` counts as its monitor being shared.
- **Fail safe:** an unknown kind still counts as sharing (with no monitor). A missed share leaks content; a false one only costs an extra strip.
- Several shares at once: shared monitors are tracked as a **set**, monitor and region shares in separate sets, and window shares as one slot (last event wins).
- **Vesktop (logged 2026-10-30):** a monitor share sends on, off ~1 s later (its preview), then on again. A region share sends `monitor` and `region` for the same monitor, and the `monitor` stream stops first while the region share goes on. One shared set used to collapse the two and end the share early.

**Flaws:**
- **No query for the current state.** If the daemon starts mid-share, it doesn't know until the next event. Accepted: rare.
- The indicator appears ~2s after the share really starts.
- Hyprland-only event. Contained in `crates/hyprland` per 016; a Niri port needs another source (e.g. portal/PipeWire).
- Window target is a title, so "which window" can't be known reliably.
- ~~Fail-safe gap~~: nameless monitor/region shares now count as sharing (2b-1).
- **Not a real count (accepted, you: "share is share"):** two apps sharing the same monitor, or two window shares, collapse into one entry. Stopping either ends SHARING (after the hide delay) while the other may still be live. A counter could get stuck "on" if Hyprland ever sends unbalanced events, and window shares can't be told apart without titles.

**Open:** none.

**101 round 3 (2026-11-23):** Hyprland 0.57 also sends `workspace` shares (target = workspace name), and the window target is its title: matched to an address inside `crates/hyprland` (cast.rs), only the address leaves. Regions still carry only the monitor.
