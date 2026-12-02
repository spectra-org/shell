# 012 Feature list
Status: accepted · Source: you

## Core: the reason this exists
- **context reactions (006)**: react to games, screen share, notifications, etc. Very important.

## Tier 1: must have (replaces Caelestia daily)
- bar
- launcher
- notifications
- OSD (volume/brightness)
- media controls
- weather
- wallpaper switcher
- screenshot tool
- lockscreen

## Tier 2: later
- dashboard
- power menu
- clipboard history
- calendar

## Flaws / notes per feature
- **Notifications:** if the *shell* is the notification server, a shell restart loses notifications, and apps sending during the restart get errors. Consider letting the daemon own the server, with the shell only drawing popups.
- **Lockscreen:** security-critical. Must use `ext-session-lock` so a crash keeps the screen locked. Needs PAM (018). Highest-risk feature; borrow from Caelestia here.
- **Wallpaper switcher:** may drive colors, see 019.
- **Weather:** needs an online API and your location. Pick a keyless API (e.g. Open-Meteo), and decide where location comes from (config, not IP lookup).
- **Screenshot:** wrap existing tools (`grim`/`slurp` or `hyprshot`), don't reimplement capture. Keep it compositor-agnostic, since grim works on Niri too.
- **OSD / media:** Quickshell has built-in PipeWire and MPRIS modules, so no daemon is needed for these.

**Note:** Core + tier 1 = 10 features. Fine, since replacing Caelestia is not near-term (015).

**Open:** none. Wallpaper ↔ colors → 019.
