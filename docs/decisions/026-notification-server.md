# 026 Who runs the notification server
Status: done · Source: you

**Decision:** The **Rust daemon** owns `org.freedesktop.Notifications` on D-Bus (module `notifications`, via `zbus`). The shell only draws popups and history from protocol messages, and sends back "dismiss" and "invoke action".

**Options:**

| | Daemon (Rust) | Shell (Quickshell `NotificationServer`) |
|---|---|---|
| Shell restart | notifications + actions survive | all lost; apps sending meanwhile get errors |
| Logic (DND, modes, filters) | in Rust, with the other logic (007) | in QML, split from the modes it depends on |
| Designs (021) | every design just renders | every design re-wires the server |
| Effort | spec by hand: images, actions, inline reply | free, already done (Caelestia uses it) |

**Why daemon:**
- You restart the shell constantly while developing. You also noted (2026-08-04) that Teams and Zen "always crash when I restart caelestia". Unverified, but a vanishing notification server is a likely cause.
- Mode reactions ("notifications off while sharing", 020) are daemon logic anyway.

**Flaws:**
- **Most work of any option.** The D-Bus spec, `image-data` hints (raw pixels → PNG file in the runtime dir), actions, and maybe inline replies (KDE extension) all have to be written by hand.
- **The daemon becomes critical.** If it crashes, live notifications are gone. Write history to disk (like Caelestia's `notifs.json`), and accept that old actions can't be invoked after a restart.
- **Name clash:** only one process can own the D-Bus name. With Caelestia or mako running, the daemon must fail with a clear error, never silently steal or wait.
- **The protocol grows.** Notifications, images and actions all go through `docs/protocol.md`, so it needs v2. Images go by file path, never inline.
- Quickshell's free extras (markup, hyperlinks in the body) have to be matched or dropped consciously.

**Open → decided:**
- Inline replies: nice to have, not in the first notifications milestone.
- History: see 027.
