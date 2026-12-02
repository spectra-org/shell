# 039 Idle: lock and screens off
Status: done · Source: you + inferred

**Decision:** Idle handling is a choice (you): `[idle] mode = "context" | "timer" | "off"`.
- `off`: only manual locking (your setup today).
- `timer`: after `lock_after_min`, lock. After `screens_off_after_min`, turn the screens off (DPMS). Any input turns them on again.
- `context`: the timer, but not while one of `except_modes` is on (default `["gaming", "sharing"]`). Apps that ask to stay awake (a playing video, a call) are respected in every mode except `off` (`respect_inhibitors = true`).
- Each step can be `0` = never.

**Defaults (you):** `mode = "off"`. When you pick `context` or `timer`, the steps default to lock 10, screens off 15.

**How (inferred):**
- The shell measures idle (Wayland `ext-idle-notify`, Quickshell `IdleMonitor`) and reports it to the daemon.
- The daemon decides (modes, config) and asks the shell to lock, or `crates/hyprland` to switch screens off (016). Rules stay in the daemon (007).

**Flaws:**
- **Shell down, no idle lock.** The measuring lives in the shell. Acceptable: no shell, no lockscreen either.
- **An exception starting mid-countdown** (a game starts at 9 min) resets nothing: the lock just doesn't fire while gaming. When the exception ends while you are idle, the lock fires at once (not after another full timeout).
- **Apps that hold an inhibitor forever** (a paused video tab in some browsers) keep the screen awake. `respect_inhibitors = false` turns that off globally.
- **Screens off with the game mode exception:** a game you watch without input (a cutscene) is covered by `gaming`. A video in a player without an inhibitor is not.
- **The DPMS dispatch** (`hl.dsp.dpms({ action = "off"|"on" })`) is checked in Hyprland 0.56.2's source, run at acceptance.
- **Shell dies with the screens off:** screens come back on only through the shell's idle report (input ends idle). Then only Hyprland's `misc:key_press_enables_dpms` / `misc:mouse_move_enables_dpms` wake them. Those are your config.

**Open:** none, beyond the defaults above.

**Rulings (plan, 2026-10-30):**
- **Exceptions ending while idle:** the lock fires at once, not after another full timeout.
- **Screens come back on** only through the shell's idle report (input ends idle). If the shell dies while screens are off, only Hyprland's `key_press_enables_dpms` / `mouse_move_enables_dpms` wake them.
- **Idle reports** after a reconnect or while the screens are already off never send a duplicate DPMS off. Input always sends DPMS on once.
- **Daemon restart with screens off:** the daemon starts not knowing the DPMS state. The shell's first `screens_off` report (sent on connect) turns the screens on if it says `idle:false` (DPMS on is idempotent), or off if `idle:true` and allowed; after that, the rule above. Not in mode `off`, which never dispatches DPMS.
- **`[lock] enable = false`** also stops idle locks (the daemon ignores lock requests).
