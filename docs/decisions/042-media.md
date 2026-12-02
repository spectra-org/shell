# 042 Media: player, panel, desktop widget
Status: done · Source: you + inferred · panel removed 2026-11-23 (you)

**Decision:** Media controls for MPRIS players, configurable like the bar and OSD. Two places now: a **media panel** and a **desktop widget** on the background. Later places (bar, lockscreen, OSD "now playing") slot in as entries without changing the rest.

~~**Panel (you):** a popup with cover art, title, artist, album, a seek bar, previous / play-pause / next, and a player switcher. Opened by the global shortcut `spectra:media` on the focused monitor (inferred: like the launcher and the wallpaper picker). Esc or a click outside closes it.~~ **Removed (you, 2026-11-23):** "I don't need the media panel." Gone: the panel (MediaPanel, MediaPanelContent), the `spectra:media` shortcut, the launcher row "Media", the "+N more" row of the PS3 switcher opening it (it now shows and pins the next hidden player; inferred), the gallery page MediaPanel and the panel columns of MediaSpoken and MusicMediaExtras. Your explicit drop overrides the keep-every-option rule; nothing is left as a config option. No config key configured only the panel (`switcher` and `look` sit under `[media.widget]` and stay), so nothing to remove or warn about. Kept: the widget (floating and docked), the lock and history media cards, the OSD, `spectra:media_toggle` / `media_next` / `media_prev` / `media_stop`. Spectra's own player's MPRIS Raise (`music_raise`) already opened the music app (or the library in its place), never this panel; unchanged.

**Desktop widget (you: "integrate it as widget into the background"):**
- A layer of the background container (037), above the wallpaper and under windows: album art, previous / play-pause / next, progress.
- `[media.widget] enable`, `monitor` (role, port or `desc:`, like the bar; default `"media"`, your DP-2, falling back to main), `position` (a corner or `center`), `size`.
- It shows only while a player exists (inferred; `show_idle = false`).
- `[media.modes] sharing = "hidden"`… per mode, like the OSD (041): `"normal"` | `"hidden"`. Default: `"normal"` everywhere (you: configurable, not fixed).

**Active player (you: "follow playing as one option, maybe enforce default player, all configurable"):**
- `player = "follow"` (default): the one playing now; if none plays, the one that played last.
- `player = "prefer"`: the first open player in `prefer = ["YT Music"]` (by MPRIS identity), else as `follow`.
- Picking a player in the panel pins it until it closes or you pick again.

**Reactions (you: "ability to, but not by default"):** `pause_on_lock = false`, `pause_on_idle = false` (screens off, 039). On unlock or wake, only what spectra paused resumes.

**Keys (you: "the default, like Caelestia"):** global shortcuts `spectra:media_toggle`, `media_next`, `media_prev`, `media_stop`. (`spectra:media` for the panel: removed 2026-11-23.) Your config binds none of them yet. You add binds later.

**How (inferred):**
- Quickshell's Mpris module, in the shell (`shell/modules/media`; 012: no daemon part for MPRIS). The visuals live in the design.
- The daemon only reads and checks `[media]` and sends it in `state.media` (additive, v1), as for the OSD. The shell reads no config (035). With the daemon down, defaults apply.
- Track titles never go to the daemon.

**Rulings (plan, 2026-10-31):**
- The widget is its own window on the `Bottom` layer, sized to the widget, not a child of the wallpaper window. It sits above the wallpaper and under windows, works with the wallpaper off, takes input only on the widget, and keeps clear of the bar.
- The pause rule lives in the daemon: `state.media.pause` = (`pause_on_lock` and mode `locked` is on) or (`pause_on_idle` and the daemon last switched the screens off). The shell pauses on false -> true and resumes on true -> false. So `pause_on_idle` follows what 039 did (context exceptions included) and does nothing with `[idle] mode = "off"`.
- Resume only what spectra paused: the shell remembers the players (by `dbusName`) that were playing when it paused them, and plays those that still exist and are still paused. A state that disappears (daemon down) is not a release.
- `[media.modes]` applies to the widget only. The panel is opened by hand.
- Daemon down: defaults apply. The widget goes on the largest screen (main, 025); pause never fires.
- `player = "prefer"` with an empty `prefer` list fails the config check.
- Panel monitor: the focused one at open time, like the launcher.
- The pin lasts until its player closes or you pick again (closing the panel keeps it; changed at the final review, 2026-11-01).

**Rulings (build):**
- The `spectra:media` shortcut opens the panel even with no player ("Nothing playing"). The four playback shortcuts do nothing without an active player.
- `media_stop` requires `canControl`.
- A remembered (spectra-paused) player that closes is forgotten, so it isn't resumed if reopened.
- Seeking in the panel happens on release of the drag, and only if the player the drag began on is still the active one.
- After each (re)connect to the daemon, a release (pause true -> false) waits 2 s, then the shell re-checks the then-current `state.media.pause` and resumes only if it is still false. A fresh daemon first sends `pause: false` before the shell's lock and idle reports reach it; without the wait, restarting the daemon while locked would resume music under the lock. Pauses (false -> true) apply at once.

**Flaws:**
- **No CLI control.** `spectra media …` would need a daemon → shell request path. Until then: `hyprctl dispatch 'hl.dsp.global("spectra:media_toggle")'`.
- **Cover art from the web.** Many players (YT Music, browsers) give an `https://` cover URL, so the shell fetches it. It leaks nothing new to that host, but it is network traffic from the shell.
- **The desktop widget shows in a monitor share** of its monitor (title, cover). `[media.modes] sharing = "hidden"` hides it, but the default is `"normal"` because you asked for nothing fixed. Suggestion: set it for your setup.
- **Browsers expose one player per tab** (or one for all), so `follow` can jump to a YouTube video you only previewed.
- **Seek and position depend on the player.** Some report no length or don't allow seeking; the bar then hides or is read-only.
- **Pause on lock can resume the wrong thing** if you paused or switched players by hand while locked (unlikely, since locked means no input).
- A widget on the background is under every window: on a monitor full of windows you never see it.
- Right after the shell starts, players are discovered asynchronously (~1-3 s). A pause request that arrives first (lock at start with `pause_on_lock`) can find nothing to pause, and players that appear while paused-for-lock are not paused.
- A typo key under `[media]` gives toml's "unknown field" error, which doesn't name the section.

**Open:**
- none. The minimal look is fine for now (you, at acceptance, 2026-11-03).

**Later (you):**
- A visualizer on the widget (needs an audio capture source like cava, shipped with spectra, not installed on the system).
- More than MPRIS gives: an own Subsonic client with lyrics. It would be another player source next to MPRIS, with its own rules for which player is active.
- Bar, lockscreen and OSD "now playing" entries.
