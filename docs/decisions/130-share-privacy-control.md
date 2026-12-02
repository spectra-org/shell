# 130 Sharing privacy: one place, quick control
Status: accepted (PV1 picked, you 2026-11-26: "go"; PB1 as the default, the recommendation, not objected to; PB2, PB3, PV2, PV3 stay unbuilt mockups) · Source: you (2026-11-24: "that's not a good solution, we need to redesign this"; 2026-11-25: one clear, quick way to choose what a share hides, live, without losing the indicator, a central place, not per-feature chips; 2026-11-26: "do the sharing privacy"; the declarative rule of 2026-11-25) + inferred (everything below: the shape, names, keys, safety rules, the variants)

**Decision:** what a share hides is declared in **one list** in config (sugar over 127's sharing preset). During a share **one quick control** changes it **for this share only**: the share chip's card (PV1), a key and `spectra privacy`. The change is never saved, ends with the share, and is logged and visible (chip, card, `explain`).

**Why:** today showing your music in a share means `spectra mode sharing off` (also drops the chip) or a preset key per feature. 127 gave the mechanism (one preset says what a share hides); what was missing is one readable place to declare it and one live switch that cannot quietly stick.

## Declared (the default stays config)
```toml
[privacy.share]
hide = ["notifications", "music", "calendar", "wallpaper", "lock", "passwords"]   # default: all
live = ["notifications", "music", "calendar", "wallpaper"]                           # may be shown during a share; default: all but lock, passwords
window_shares = "same"     # "same" (default) | "relaxed": a window share hides only `hide_for_window`
hide_for_window = ["passwords"]
```
- **Items** (user words, each a group of 127 settings): `notifications` (privacy.notifications + notifications.dnd), `music` (privacy.music), `calendar` (privacy.calendar), `wallpaper` (privacy.wallpaper + privacy.share_wallpaper), `lock` (privacy.lock), `passwords` (privacy.vault). Nix: `programs.spectra.settings.privacy.share.hide = [ … ];`.
- It compiles into the sharing preset's two modes (`sharing`, `privacy`); a `[modes.privacy]` set key still wins key by key (127). An item left out of `hide` is a **privacy warning** as today. rules.d cannot weaken it (config is locked against rules.d, 127).
- `live` is the safety valve: an item not in it is shown locked in the card ("Set in config") and refused by the CLI. Passwords and lock are out by default (showing a vault list to a call is rarely meant).

## Live, for this share only
- **The override layer:** a hidden mode `share-override` (priority 200, above the preset's 100) whose `set` the daemon changes at run time; active while `sharing.active`. Nothing is written to disk; it is cleared when the share ends (after the end delay, so a stream that restarts keeps it), on a config reload of `[privacy.share]`, and on a daemon restart. Two overlapping shares are one session.
- **Hold first:** during `sharing.held` (the first moment, before the share is confirmed) overrides do not apply; the card shows the switches disabled with "Hold". The hold is never shortened.
- **Card (PV1, recommended):** the share card gains a "Hidden from this share" list, one row per item: icon, name, a line of what it hides, a switch (on = hidden). Changed rows carry "shown for this share"; "Show all · Hide all" below, "Back to config" when anything changed. Locked items show a lock and "Set in config". Hover shows the card; a click pins it (as today), so the switches can be used without it closing.
- **Keys:** a global `spectra:sharePrivacy` pins the card on the focused monitor with the keyboard: `1`–`6` toggle, `A` show all live items, `H` hide all, `R` back to config, `Esc` close. Bind: `hl.bind("SUPER + SHIFT + P", (hl.dsp.global("spectra:sharePrivacy")))`.
- **CLI:** `spectra privacy` (what is hidden now, and why: config, override, hold), `spectra privacy show <item>|all`, `hide <item>|all`, `reset`; `--json`. Outside a share: exit 1, "no share; defaults are [privacy.share] in config". Protocol: one additive v1 message `privacy_override { op, items }`; `state.share_privacy` `{ items: [{ name, hidden, source, live }], changed }`.
- **Visibility:** the chip says when something is shown (PB1, a yellow dot, recommended); `rules explain` lists the override mode with each value's source `override (card|key|cli, 14:02:11)`.
- **Logged:** one line per change (`privacy: music shown for this share (card)`), the item names only.

## Interplay
- **Share picker (123):** PV3 puts the same toggles in SP1's footer, applied when the share it starts is confirmed. Recommended **not** as the first step: restored shares (token) skip the picker, and a choice made before the share is confirmed races the hold. Later, as an option.
- **Indicator (101):** kept in every variant; the chip is the entry point.
- **Window shares:** Spectra's popups and widgets are layer surfaces and not in a window share, so hiding them there protects nothing; `window_shares = "relaxed"` lets a window-only share hide just `hide_for_window`. A mixed share (window + screen) is a screen share. Default stays "same" (safe; you decide).
- **Privacy mirror (Later, maybe):** would sit in this card as a "what they see" thumbnail; not part of this decision.

## Flaws
- Another layer (config list → preset → override mode); "why is music showing" now has three answers, so `spectra privacy` and `explain` must say which.
- A live click can show something private by mistake mid-call; only the yellow dot and the log say so. No confirm step (it would slow the quick path).
- `live` excluding passwords means the card can't show them at all; someone who wants that must change config.
- `relaxed` window shares trust that Hyprland never composites layer surfaces into a window capture (true for 0.57.1, not a promise).
- The items group settings (`wallpaper` = two); a finer split needs `[modes.privacy]` keys.
- Showing an item for a share sets its settings to their defaults at priority 200, so a lower mode that also sets them (a meeting mode holding DND) is outranked for that share.
- `spectra mode sharing on` by hand counts as a confirmed share: overrides work without a real stream (handy for tests, and what the mode means).

## As built (inferred, overrule freely)
- `[privacy.share]` lives in `crates/rules` (sugar over the preset); the item → settings table is data (`[items.*]` in `presets/sharing.toml`). Items are a closed enum (`ShareItem`), so Nix gets an enum type.
- The override mode is the preset's `share-override` (on while the `sharing` mode is, which is exactly "after the hold"); a relaxed window share is a second preset mode `share-window` (priority 150, condition `sharing.window_only`: windows only, no monitor, region or workspace), filled only when `relaxed`, so an override still beats it.
- Hiding an item that config already hides drops its override (the row reads "as config" again) instead of storing a no-op.
- The chip's dot (`state.share_privacy.shown`) is on while anything is visible during a confirmed share, whether by an override, a relaxed window share or a config that leaves an item out.
- No reply on the card's switches (the shell ignores the `privacy` reply); the CLI exits 1 with the reason.

## Open
- `notifications` as one item, or DND split out ("show popups but stay quiet").
- Defaults of `live` and `window_shares` (built: all but lock and passwords; "same").
- Names (built: `[privacy.share]`, `share-override`, `share-window`).
- PV2 named levels and PV3 picker chips (mockups, unbuilt); PB2, PB3 unbuilt.
