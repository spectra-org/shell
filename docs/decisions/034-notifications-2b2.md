# 034 Notifications, part 2 (milestone 2b-2)
Status: done · Source: you + inferred

**Decision:** 2b-2 delivers the history panel, per-app rules (027), raw images and the fixes left over from 2b-1. Order: panel → rules → images (inferred: you didn't mind). It's one milestone; images can be cut if it grows too big.

**History panel (you):**
- Opened by the Hyprland global shortcut `spectra:history`. You bind the key yourself (your config is Lua: `hl.bind("SUPER + N", (hl.dsp.global("spectra:history")))`). Until then, `hyprctl dispatch 'hl.dsp.global("spectra:history")'` opens it.
- Appears on the focused monitor at the right edge, on the overlay layer, and takes the keyboard while it's open.
- Newest entries first.
- Keys:

  | Key | Action |
  |---|---|
  | `↑` / `↓` | select |
  | `Enter` | run the default action, like clicking a popup. Does nothing if the app is gone. |
  | `Delete` | remove one entry |
  | `Shift+Delete` | clear everything |
  | `Esc` or the shortcut again | close |

  `Enter` was inferred (you: "idk"). After `Enter` (or a button in the panel) runs the action, the panel closes and the entry leaves history: acting on it means it's handled (you, 2026-10-29). The same goes for clicking a popup.
- **Privacy:** the panel closes the moment a share starts and won't open again until SHARING is off, matching popups (033). It follows `state.share_hold` (additive, v1).

**Expiry works like Caelestia (inferred, you like its behavior):** when a popup times out it only hides. The notification stays open for the app. We stop sending `NotificationClosed(expired)`, which made Teams and Discord drop their click handlers, so `Enter` from history still works. The app is told "closed" only on dismiss, delete or clear. Exceptions: a notification that was never stored (transient, `popup_only`), or one pushed out of history by the 500 cap, still gets "expired", because nothing could click it later.

**Per-app rules (027)** live in config. The first matching rule wins, and every key a rule gives must match exactly:
```toml
[[notifications.rules]]
app = "KDE Connect"          # also: desktop_entry, category, urgency (low|normal|critical)
category = "device.battery"  # example only. Real values need a capture (see Open)
action = "ignore"            # ignore | popup_only | keep_all
```
- `ignore`: dropped. No popup and not stored, though the app still gets a valid id.
- `popup_only`: shown, never stored.
- `keep_all`: a replace starts a new history entry instead of overwriting. Only the popup updates.
- The `desktop-entry` and `category` hints are now stored, and the panel shows them, so you can see what to match on.
- There is no text matching (027, 020).

**Raw images (`image-data`), like Caelestia:** Caelestia saves each raw image as a small PNG in its cache and uses that file. We do the same in the daemon, because the daemon owns D-Bus (026) and QML never sees the raw bytes.
- Saved to `$XDG_CACHE_HOME/spectra/notif-images/<hash>.png`, scaled down to at most 256 px.
- Precedence follows the spec: `image-data` > `image-path` > `app_icon`.
- **Better than Caelestia:** files no longer referenced by history are deleted. Caelestia never cleans up; yours holds 1915 files (9 MB) since August.

**Fixes carried from 2b-1:**
- A replaced entry moves to the top of history.
- Bodies are capped at 8 KiB.
- `next_id` is saved, so ids never repeat after a clear plus a restart. Before this, one app could replace another app's popup.
- Restored entries offer no actions.
- `spectra history` says when notifications are disabled.
- Popups and the panel show the image or app icon. Today `icon-static` is advertised, but nothing is drawn.

**Protocol (additive, v1):** `state` gains `history_rev`, which goes up on every history change. An open panel re-requests `history` when it changes, so history isn't pushed to every client.

**Flaws:**
- No longer sending "expired" means apps keep every unread notification open for as long as they run. That's the same as Caelestia, and harmless.
- `Enter` on an entry from a previous session does nothing, because its app handlers are gone.
- Rules only take effect after a config change plus a daemon restart. There is no live reload yet.
- "Make a rule from this notification" (027) is **not** in 2b-2. Under home-manager the config file is read-only, so the daemon can't write rules. For now the panel shows the keys to copy.
- 256 px thumbnails are blurry if a design ever shows big images.

**Open:**
- Real rule values: capture what KDE Connect and Teams send, with `dbus-monitor "interface='org.freedesktop.Notifications'"`. It's read-only and works while Caelestia runs, but it records message text, so you run it yourself or tell me to.
- How a "make a rule" action should work: a copied snippet (Quickshell has `clipboardText`), or a rules file the daemon owns.
