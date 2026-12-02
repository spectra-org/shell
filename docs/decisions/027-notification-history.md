# 027 Notification history
Status: accepted · rules built in 034 · Source: you

**Decision:** Baseline = **Caelestia's behavior**, plus **per-app rules** that change what gets shown and kept.

**Caelestia baseline (keep):**
- Kept until you close it; survives restarts
- DND hides popups but still stores
- "Clear all"

**What you hate → rule:**

| Problem | Rule |
|---|---|
| KDE Connect "phone battery %" clutters history | `ignore` (drop entirely) or `popupOnly` (show, never store) |
| Teams keeps only one entry and the rest are lost (it replaces/closes its own notifications) | `keepAll`: a replaced or app-closed notification stays in history as its own entry; only the popup is updated/closed |
| Things you can't think of yet | "Make a rule from this notification" action in history (e.g. "never store this") |

**Rule actions:** `default` · `ignore` · `popupOnly` · `keepAll` (more later).
**Rule matching:** app name, `desktop-entry` hint, `category` hint, urgency. Rules live in config (home-manager, 018).

**Also (from the candidates):**
- `transient` hint → popup only, by default
- Cap: keep at most 500 entries (oldest dropped). Generous, but not infinite.

**Flaws:**
- ⚠️ **KDE Connect also mirrors your phone's notifications under the same app name.** Matching on app name alone would drop those too. The battery one may only be distinguishable by `category`/hints, or by text. Needs real data → see Open.
- `keepAll` on an app that uses replace for progress bars (downloads, music) floods history. It's per app on purpose, never global.
- Text matching is the last resort only: fragile, and it puts message content in config (020).

**Open:**
- Built in 034 (`ignore`, `popup_only`, `keep_all`). Still open: real KDE Connect and Teams values (the history panel shows `desktop_entry · category` to copy), and the "make a rule from this notification" action.
