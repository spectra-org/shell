# 094 Unknown entries are left out, not fatal
Status: done · Source: you (2026-11-22) + inferred

**Decision:** an unknown value in `[bar] entries`, `[[bar.monitors]] entries`, `[lock] entries` or `[[lock.monitors]] entries` (e.g. `"home"` in a build without the Home Assistant app, or a typo) no longer makes the whole config invalid (you). It is left out, logged once per config load (`spectra: config warning: bar: unknown entry "home" (left out)`) and listed in the state as `config_warnings` (shown by `spectra status`; absent when empty); the rest of the config applies (you). Entries of optional apps that are known but whose app or service isn't there at runtime (home, calendar, weather) the shell hides silently (you; it already does: their QML shows nothing without their data). The OSD's `entries` stay strict (inferred: it has no app-backed entries). Every other validation error stays fatal (inferred).

**Why:** one bar entry for an app that isn't installed stopped the daemon at start.

**Flaws:** a typo no longer stops anything; it only shows as a log line and in `spectra status`, so it is easier to miss. `config_warnings` is cleared and republished on each reload.

**Open:** a visible hint in the shell for warnings (not asked for).
