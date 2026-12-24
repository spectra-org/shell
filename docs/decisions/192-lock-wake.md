# 192 The lock at boot and after a wake: there at once, whole
Status: done (you, 2026-12-24: "wokrs") · Source: you (2026-12-23, the laptop) + inferred (the fixes)

**Reports (you):** "id prefer it if the lockscreen was already visible when the computer boots (and the lock is started on boot per option) … i just see the normal desktop with the shell first and then after that it starts the lock animation"; "when bringing the laptop screen back up i see the lock screens sidebar but the rest is just clear, and after a second it loads in the clock + login field. also the fingerprint seems to need a few seconds … same happens out of hibernate".

**Causes (source and probes):**
- **Boot:** `at_start` was only the daemon's: the shell locks on `state.lock_request`, which it gets only after the design loaded, drew the cached wallpaper and bar (`StateCache`) and connected to the socket. Quickshell reloads the design's windows first and the singletons (Lock's state) after (`EngineGeneration::onReload`), and the request then played the lock-in from the desktop (blur/push, ~0.6 s).
- **Wake:** a lock asked for by `PrepareForSleep` played the same lock-in. Hyprland sends `locked` after the first lock frame on every output (`onLockscreenRenderedOnMonitor`); the shell reports `locked` on that, the daemon drops the delay inhibitor and the machine sleeps about there: the drawer had started its slide, the backdrop was fading in, the clock and field wait 250 ms (`LockMotion.columnDelay`). Qt's animations run on frames, so on resume they go on from that frame: the drawer, a see-through or half-faded backdrop, the clock and field a moment later. A lock just started (shortcut, idle) when the lid closes: the same, the daemon saw `locked` already.
- **Finger after a wake:** the conversation started at once, met a reader fprintd had not resumed yet (an error before any prompt) and waited 1, 2, 4 … s (shell) while the daemon asked again at 1, 2, 4 … s; the field showed no fingerprint glyph until the first prompt.

**Decision:**
- **At once (`state.lock_at_once`):** the daemon publishes it while a sleep is coming (`PrepareForSleep(true)` until the wake) and from an `at_start` request until the first unlock. A lock that is at once (or becomes it mid-lock-in) shows whole and opaque from its first frame: no lock-in, no see-through start.
- **Settled before `locked`:** the shell reports `locked` only once no lock view is still in its lock-in (capped at 3 s), so sleep waits for the whole lock, also for a lock-in that was already running. `sleep_wait_ms` default 2000 → 4000 (max 4500; logind's own cap is 5 s): a slow laptop builds its lock surfaces in time.
- **Boot lock in the shell:** `state.lock.at_start` (the config's, also in the state cache now, with the rest of `lock`). On the first load of a qs process (not a reload), with the cache saying `at_start` and no `locked-at-start-<instance>` marker, Lock locks at once before the session lock is created, so the session lock is the first thing qs asks Hyprland for and its first frame is the lock (Hyprland draws the lock over anything mapping meanwhile). The daemon's request then finds it locked and writes the marker as before.
- **Finger after a wake:** faster first retries, same ~30 s budget: shell 250 ms doubling (eight tries), daemon 0.25, 0.5, 1, 2, 4, 8, 16 s. New status `starting` (a conversation started, no prompt yet): the glyph shows at once; after 1 s the slot says "Fingerprint starting…".
- Not changed: the lock surfaces live as long as the lock (Quickshell recreates one only for a re-plugged output, then shown whole, as before); nothing is unloaded on DPMS off.

**Checked (nested Hyprland 0.57.2 in headless labwc, `tools/lock-motion-test/boot.sh`):** with `at_start` cached and no daemon, the session lock is made 3 ms after the design loads, before the first layer surface maps; Hyprland confirms it 75 ms later; every frame grim took from qs's start is Hyprland's background, then the whole lock (clock, date, field, drawer), nothing between. Probes: `tools/lock-motion-test/atonce.qml` (sleep, start, a sleep during a lock-in, the marker), the finger's `starting`.

**Flaws:**
- The first boot after this change (or after `at_start` was turned on) has no cache yet: that one boot still locks from the daemon. A deleted or stale cache too.
- Before qs runs at all, Hyprland shows its own background (`misc:background_color`, the logo): only the compositor's config can change that.
- Unlocking before the daemon ever connected (seconds-fast typing on a slow boot) gets the daemon's pending at-start request once more: one more password.
- `on_lock` commands and the marker come after the lock-in now (~0.6 s later).
- The 3 s settle cap: a view that never reports its lock-in done still reports `locked` then.
- The faster finger re-arm let a power-button reader's kept wake press unlock right after a hibernate (you, 2026-12-24: "yes i woke it with the power button, reader is in it"): 193 drops a match that quick (`[lock] fingerprint_fresh_ms`).
- `locked` flapped off/on/off at every unlock (you, your journal: `rules: mode locked` on/off within a second), so `on_lock` ran again: fixed in 193.

**Open:** whether an at-once lock should fade its wallpaper in when the decode is late (now it pops in over the opaque base).
