# spectra-notifications

The notification server module: the daemon owns `org.freedesktop.Notifications` on the session bus and keeps popups, the history and do not disturb. The shell draws popups and the history panel (SUPER + N, `spectra:history`). Off by default; the user runs it instead of Caelestia's.

## How it works now
- `server/` (zbus adapter) takes `Notify`/`CloseNotification` calls and parses hints (`image-data`, `desktop-entry`, `category`, urgency, KDE Connect's `x-kdeconnect-source-device` as `origin`: the card names the device, 175); `store/` is the pure popup and history logic; `policy/` holds the rules and DND; `run/` ties them together in the module loop.
- Published to the shell: `PopupsChanged` (`state.popups`), `NotificationsInfoChanged` (`state.notifications`: history look and place, DND, focus), `HistoryChanged` (bumps `state.history_rev`; the shell then asks for the history).
- Popups expire after `default_timeout_ms` (5000) unless the app sets a timeout; critical ones stay. With DND on, only critical ones pop up; history stores everything.
- Rules: `[[notifications.rules]]`, exact keys (`app`, `desktop_entry`, `category`, urgency), the first rule whose keys all match decides. No text matching.
- Images: raw `image-data` is validated (untrusted sender), downscaled to at most 256 px and cached as PNG in `$XDG_CACHE_HOME/spectra/notif-images`; pictures gone from disk are dropped from history.
- Stored: history in `<state>/notifications.json` (capped, debounced save), DND in `<state>/dnd.json` (survives restarts). `spectra dnd [on|off|toggle]` or the bell in the panel.
- A click runs the app's "default" action and asks Hyprland to focus the app's window (`FocusApp`, matched in crates/hyprland); `[notifications] focus = "switch"|"bring"|"none"`; `[notifications.history] keep_clicked`, `keep_dismissed`.
- History looks: `[notifications.history] look = "stacks"` (default), `caelestia`, `cards`, `timeline`, `filters`; `place = "drawer"` (default) or `float`; `split_by_image`, `no_split`. Stacks cards show their actions (chips) and × always, no hover needed (`actions = "always"`, default; `"hover"` shows them only under the pointer); the other looks open a card on a click to show them.
- Inline reply (170, PN3; KDE's extension): with `[notifications] reply = true` (default) `GetCapabilities` lists `inline-reply`; a notification with the `inline-reply` action gets a Reply button that turns into a field (`x-kde-reply-placeholder-text` as its placeholder; `NotifReply.qml`). The `reply` client message makes the loop emit `NotificationReplied(id, text)` to the sender's unique bus name only (`run/reply.rs`), then close it (2) and drop it from history. The text is never logged (`ReplyText` hides it from Debug) or stored. A popup with an open field is held (`popup_hold`) and takes the keyboard; the field state lives in the Notifications singleton (cards are rebuilt on every state push).
- Disabled: the loop still publishes settings and DND but never touches D-Bus or the history file. A failed connect or a taken name is logged once; it never fails the daemon.
- History: decisions 026, 027, 033, 034, 061, 091, 104 (docs/decisions/). 091 replaced 061's history looks as the default ("grouped" dropped).

## Files
- `src/server/`: D-Bus interface, hints, signals, sender pid.
- `src/store/`: popups, history, the cap and on-disk JSON.
- `src/policy/`: `rules.rs`, `dnd.rs`.
- `src/run/`: the loop, its state, click activation, inline reply.
- `src/images.rs`: image cache; `src/feature.rs`: `NotificationsFeature`.
- `shell/modules/notifications/`: data (Notifications.qml, cards.js, historyRows.js).
- `shell/designs/minimal/notifications/`: popups and the history looks.
- Gallery pages History, HistoryStacks, HistoryCaelestia, Notifications, Popups, PopupsReply, HistoryReply; scroll probe `tools/scroll-test/`.
