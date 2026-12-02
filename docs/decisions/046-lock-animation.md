# 046 Lock and unlock animation
Status: done · Source: you + inferred

**Decision:** Locking and unlocking animate, with today's layout: no card and no spinning lock icon (you: "animate our column"). Motion and timings are Caelestia's.

**Lock (inferred from Caelestia):**
- The background fades in over 600 ms (Caelestia's StandardLarge).
- On the input monitor (you: "input monitor only"), the column (clock, date, weather, password) grows from 0 to full size over 500 ms with Caelestia's overshoot curve, and fades in over 200 ms.
- The other monitors' content just fades in with their background.

**Unlock (you: "yes, like Caelestia"):**
- After the password is accepted, the input monitor's column shrinks to 0 and fades out, and every background fades out over 600 ms. Only then does the session unlock.
- If the animation hasn't finished after 2 s, the session unlocks anyway (inferred), so a broken design can't keep you locked out.
- Keys typed while it runs are ignored.

**What shows around the fade (you: "configurable, all combinations"):**
- `[lock] lock_from = "desktop"` (default) | `"black"`: what the lock fades in from.
- `[lock] unlock_to = "desktop"` (default) | `"black"`: what the unlock fades out to.
- Both default to the desktop (you, after building: "desktop to lock to desktop looks just far better"). This loosens 038's rule that the lock is opaque from the first frame: for about 0.6 s after locking, your windows fade out under the lock.
- `"desktop"` relies on your `session_lock_xray = true`. The lock surface is transparent only while that fade runs, and opaque at all other times.

**Off switch (inferred):** `[lock] animation = true` (default). `false` gives today's instant lock and unlock.

**How (inferred):**
- `crates/lock` validates the three keys. They reach the shell in `state.lock` (additive).
- The lock module owns the timing. A successful unlock sets `unlocking`. The design plays its animation, then calls `finishUnlock()`, and the 2 s timeout covers a design that never calls it.
- The design owns the motion, so another design can animate differently.
- The daemon hears "unlocked" when the unlock animation starts, so a suspend, idle lock or `spectra lock` during it locks again (ruled at the final review: otherwise a suspend in that moment would wake unlocked, 038).
- Unchanged:
  - A lock the compositor drops unlocks at once, with no animation.
  - Lock at start (040) and the preview mode animate like a normal lock.

**Flaws:**
- **The unlock lands about 0.6 s after Enter.** Keys typed in that time are lost.
- **`on_unlock` commands run when the unlock animation starts,** about 0.6 s before the session really unlocks.
- **By default, your windows stay visible for about 0.6 s after the lock engaged** (`lock_from = "desktop"`). They are fading out and input is already blocked, but anyone looking sees them.
- **Without `session_lock_xray`,** `"desktop"` probably looks like `"black"`: Hyprland draws nothing under the lock. Not checked.
- **Only the input monitor's content moves.** The others only fade.
- **The values are copied from Caelestia** and fixed in the minimal design, not settings.
- **If the wallpaper isn't decoded yet,** the fade starts from black, or with `lock_from = "desktop"` the desktop stays fully visible for the 600 ms and then turns black. Usually it comes from the pixmap cache at once (038).
- **A Quickshell reload during the unlock animation asks for the password again.**
- **A design that ignores the animation API** freezes for 2 s after a correct password before the timeout unlocks.

**Later (you, 2026-11-19: "seems hard to do"):** the lock-in is not seen: it starts within ms of the lock, but the lock surfaces' first frame (blurred wallpaper at full size) comes only after about 0.9 s, and with lock_from = "desktop" what shows first is not the start state. Logging showed six views (three hidden preview windows besides the three surfaces). Tried and undone: a 5 s fresh window instead of 1 s, waiting for `secure`, for the wallpaper and for a drawn frame.

**Open:**
- none. You accepted it on 2026-11-18 ("works").

**Later:** Caelestia's card with the spinning lock icon as another look; a wrong-password shake.
