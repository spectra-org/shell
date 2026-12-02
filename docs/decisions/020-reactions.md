# 020 Reactions catalog
Status: open · Source: you + ideas (marked 💡)

Format: **when** → **then**. Living list. Not all of these get built.

## Yours
| When | Then |
|---|---|
| screen share starts | notifications off |
| game starts | other monitor shows stats (CPU/GPU/RAM/FPS) |
| music playing | MPRIS controls appear somewhere |
| notification arrives | _something, undecided_ |

## 💡 Ideas
| When | Then |
|---|---|
| mic or camera in use | "live" indicator in bar |
| call notification (Teams/Discord) | pause/duck music |
| headphones unplugged | pause music, OSD shows new output |
| fullscreen video | hide bar, notifications off |
| idle / AFK | standby screen (LCARS design), pause music |
| locked | pause music |
| game exits | undo everything game-start did |
| CPU/GPU temp high | warning state |
| network down | alert in bar |
| long terminal command finishes while you're elsewhere | notification |
| meeting in 5 min (needs calendar) | banner / countdown |
| evening | warmer screen (hyprsunset) / night theme (019) |
| notification from chosen app/person | highlight, bypass DND |
| URL / hex color copied | quick-action chip (open, preview color) |

## Modes (accepted)
Contexts set a **mode**, and modes trigger reactions:
`game started` → mode **GAMING** → stats on monitor 2, DND, bar hidden.

- Modes are nameable, visible in the bar, and switchable by hand (`spectra mode gaming`).
- One place to say what each mode does, instead of N×M if-rules.

**Flaw:** this is a step towards a rule engine. Start with a few hardcoded modes only.

## Flaws in current list
- **"Other monitor shows stats"** assumes 2 monitors. With one monitor: overlay, or nothing?
- **"Game started"** = game on screen (008). Stats on monitor 2 stay while you glance at it.
- **Notification-triggered reactions** read notification content, so keep matching local and simple (app name, urgency), not message text.
- **"Notifications off"** (decided) = no popup, no sound, still kept in history.

## ⚠️ Modes must combine
Gaming + Discord call is a normal combination. So modes are **not exclusive**: several can be on at once (`GAMING` + `CALL`).
- **Conflicts:** two active modes can want opposite things (GAMING hides popups, CALL wants call notifications).
- **Rule (narrowed, you):** either **priority order** between modes, or **explicit exceptions** per mode. Not "most restrictive wins".
- **Deferred:** pick when the 2nd mode (CALL) gets built. The thin path has only GAMING, so no conflict yet.
- **Flaw:** whichever is picked, every mode setting must be resolvable by it. Avoid mixing both mechanisms.
