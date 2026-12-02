# 038 Lockscreen (milestone 6)
Status: done · Source: you + inferred

**Decision:** The shell draws the lockscreen with `ext-session-lock` (Quickshell `WlSessionLock`), so a crash keeps the session locked (012). Password via PAM. Modular like the bar: entries in config, drawn by the design (021).

**What it must keep from your setup (inferred, read from your config):**
- **Keyring unlock.** You log in automatically and the session locks at start. Your lockscreen password unlocks gnome-keyring, and Signal, Nextcloud and Bitwarden wait for that. So the PAM stack includes `pam_gnome_keyring`, as Caelestia's does.
- **Lock at start.** Official way: `[lock] at_start = true` (040). The alternative, if you prefer a script: your startup script calls `caelestia:lock`. It becomes `spectra lock --wait` (waits for the daemon to start, up to 60 s; the request then stays pending until the shell locks). After 60 s without a daemon it exits with an error and sends nothing, so use `spectra lock --wait || hyprctl dispatch 'hl.dsp.global("spectra:lock")'` (the shortcut locks in the shell without the daemon). The script lives in your configuration, so you change it.

**Contents (you: "room for whatever I could want, modular"):**
- `[lock] entries`, like the bar's: `clock`, `date`, `password` now. Later entries (media, notification count, weather…) slot in without changing the lock.
- `background = "wallpaper"` (that monitor's current wallpaper, blurred; you) | `"color"` | an image path. `blur` is configurable, 0 = none.
- Per monitor overrides with `[[lock.monitors]] match = …`, as in the bar (036).

**Password field (you: main, but configurable):**
- `input = "main"` (default) | `"focused"` (the monitor focused when it locked) | `"all"` | any monitor spec (role, port, `desc:`).
- One shared password buffer. Whichever monitor has keyboard focus, typing goes into it, so the field never "loses" keys on a monitor that doesn't show it.
- If the spec matches no monitor (unplugged), the field shows on every monitor.

**Triggers:**
- `spectra lock` (CLI), the global shortcut `spectra:lock`, idle (039), and **before sleep** (you: "it should be locked when I wake it up").
- **Before sleep:** the daemon holds a logind *delay* inhibitor for sleep. When logind announces sleep, it asks the shell to lock, waits until the shell reports locked (at most `sleep_wait_ms`, default 2000), then releases the inhibitor so the machine sleeps. On wake it takes a new inhibitor. `before_sleep = true` by default.
- Locking is the shell's job, and the shell tells the daemon. The daemon publishes a **`locked` mode**, so every module can react to it like gaming or sharing (e.g. `[wallpaper.modes] locked = …`).

**Reactions (you: "configurable, abstract, by default nothing"):**
- `[lock] on_lock = [[…]]`, `on_unlock = [[…]]`: commands to run, e.g. `["playerctl", "pause"]`, `["wpctl", "set-mute", "@DEFAULT_SOURCE@", "1"]`. Empty by default.
- Built-in actions (pause media, mute mic, and restore exactly what was on before) come later as named actions, usable from any mode, not only lock.

**PAM (inferred, borrowed from Caelestia):**
- A PAM file shipped with the shell: `pam_faillock` + `pam_unix` + `pam_gnome_keyring`. Its folder is configurable (`pam_dir`), for non-NixOS paths.

**Building it safely (inferred):**
- A **preview mode** (`SPECTRA_LOCK_PREVIEW=1|pam`, set when starting qs) draws the lockscreen in a normal window, without the session lock (and without PAM, unless `=pam`). All design work happens there. The real lock is only tested at your acceptance, with a way back ready (below).

**Flaws:**
- **A crash locks you out of the session**, by design. Hyprland then shows its "lockscreen crashed" screen. Recovery needs `misc:allow_session_lock_restore = true` in your Hyprland config, so a restarted shell can take over the lock, or a TTY. Without it, the only way out is killing the session. You add that line, not me.
- **`session_lock_xray = true`** is set in your Hyprland config: Hyprland keeps drawing your windows under the lockscreen. Any transparent pixel of the lockscreen shows them. The lock surface is therefore always opaque, whatever the design. Exception (046): during the lock and unlock fades from or to the desktop, the default.
- **faillock:** after 3 wrong passwords, `pam_faillock` (defaults) locks the account for 10 minutes, including the lockscreen. Caelestia has the same. Configurable in the PAM file, not in spectra.
- **The PAM file names a NixOS path** for `pam_gnome_keyring`. Other distros need `pam_dir`.
- **Media and notification content on the lockscreen** are visible to anyone at your desk. Entries are opt-in, and notification entries would show a count only.
- **Two shells can't both lock.** Caelestia must stay stopped (015), and your `SUPER + BACKSPACE` bind changes to `spectra:lock`.
- **Lock before sleep can miss.** If the shell is down, or takes longer than `sleep_wait_ms` to lock, the machine sleeps unlocked or wakes on a lock that appears a moment late, showing your desktop for that moment. logind caps delay inhibitors at 5 s (`InhibitDelayMaxSec`). The daemon logs it when the wait runs out.
- **logind is on the system bus.** The lock module talks to `org.freedesktop.login1` (zbus, already used for notifications). Without logind (non-systemd), no lock before sleep.
- **A full shell restart while locked** (a crash, not a reload): the restarted shell reports `locked:false`, so the daemon drops `locked` mode and runs `on_unlock` although the session stays locked (needs `allow_session_lock_restore`, then lock again).
- **Preview with a live daemon** reports `locked: true` for an overlay that isn't a session lock. Quitting qs during a preview lock leaves the daemon at `locked` until a shell reports again; idle and sleep lock requests are ignored meanwhile.
- **A reload while locked** briefly reports `locked:false`, then `true`: the daemon runs `on_unlock`, then `on_lock`.
- **A daemon restart while locked** runs `on_lock` again (the shell reports `locked:true` to the new daemon).
- **A faillock lockout** shows "Wrong password", not the lockout reason.
- **No retry:** if the compositor refuses or ends the lock, the shell notices (at once, or within 5 s), reports unlocked and does not try again. It also sends `lock_failed`, so the daemon drops its pending request and a later `spectra lock`, idle or sleep request locks again.

**Rulings (plan, 2026-10-30):**
- **Preview** is the env var `SPECTRA_LOCK_PREVIEW=1` (no PAM, any Enter or Esc closes) or `=pam` (real PAM, Esc also closes), set when starting qs. It replaces `spectra lock --preview`: no extra protocol, and `=pam` lets you check password and keyring before the real lock. Preview draws overlay windows instead of `WlSessionLock` and reports locked/unlocked as usual (at once).
- **Lock requests are state:** `state.lock_request` stays `true` until the shell reports `locked: true`. So `spectra lock --wait` at login (it waits only for the daemon), a shell restart and sleep all work the same way. Cost: a request made while the shell is down locks as soon as the shell comes up (the safe side).
- **The `spectra:lock` shortcut locks in the shell directly**, so it works with the daemon down. Without daemon state the lockscreen uses the defaults (`clock`, `date`, `password`; black background).
- **PAM:** Caelestia's stack without `nullok`, so an empty password never unlocks. Enter on an empty field doesn't try PAM at all (faillock counts every try).
- **`[lock] enable = false`:** the daemon ignores lock requests (CLI, idle, sleep) and holds no sleep inhibitor; the shortcut does nothing.
- **Password field:** on an input monitor whose `entries` lack `password`, the field is appended at the end.
- **`locked` mode has no manual setting:** `ModeRequest` for `locked` is ignored, and the CLI's `mode` command doesn't offer it.
- **`on_lock` / `on_unlock`:** commands run one at a time in order, each capped at 10 s (a hung command delays the next by up to 10 s).
- **Color** must be `#RRGGBB` (opaque).
- **Reporting:** the shell reports `locked` only once Hyprland confirms the lock (`secure`); in preview at once.
- **Reload:** lock state survives a Quickshell reload (PersistentProperties and a reloadable lock hold; fails closed). `shell.qml` uses a LazyLoader for that.

**Open:**
- Look of the minimal design's lockscreen (you decide at acceptance, like the bar).
