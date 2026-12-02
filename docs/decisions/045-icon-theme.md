# 045 Icon theme: follow GTK, like Caelestia
Status: done · Source: you ("caelestia has the icon theme working properly") + inferred

**Decision:** The shell runs with `QT_QPA_PLATFORMTHEME=gtk3` (an `Env` pragma in `shell/shell.qml`), so Qt takes the icon theme from your GTK settings (`gtk-icon-theme-name`, Papirus-Dark for you), as Caelestia's service does. It overrides your session's `qt5ct`, which gives Quickshell no icon theme. Apps the launcher starts get the session's original value back (`core/SessionEnv` reads it from `/proc/self/environ`; unset again if it was unset).
**Why:** without a working platform theme Qt has no icon theme, so tray icons asked for by name (Nextcloud's `state-ok`) showed the missing-image placeholder. A `DefaultEnv` pragma isn't enough, as your session sets `qt5ct`.
**Flaws:**
- Qt also takes fonts and the widget palette from GTK, not qt5ct/Kvantum, which shows in the tray's right-click menus (Caelestia looks the same).
- Your qt5ct setting is ignored by the shell itself; to use another theme for the shell, change the pragma.
- Only variables listed in `SessionEnv.overridden` are restored for launched apps; a new `Env` pragma must be added there too.
**Open:** none.
