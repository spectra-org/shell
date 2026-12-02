# 119 Tray: icons in the theme's primary, stable group entries, groups set by hand
Status: done (merged 2026-11-25; `tint = "spread"` by hue the default, "Move to group" off by default) · Source: you (2026-11-24: "the theme isn't applied to the systray thing"; the live bar showed Vesktop pink, Bitwarden blue, a green icon with `tint = "accent"`; then "yes primary should be default"; group entries need runtime ids like "Signal_status_icon_1": match something stable, and let me move items between groups at runtime, remembered in Spectra's state) + inferred (the details below)

## Tint
**Why:** `tint = "accent"` (062) works as built: the icon's main hue picks the *nearest* theme accent. With a scheme that has all nine palette roles (every wallpaper scheme, 098), a pink icon gets the scheme's pink and a blue one its blue, so the tray keeps each app's colour family. A probe with real SNI items on a private bus (IconPixmap and IconName, your tray config and wallpaper theme) confirmed that the shader runs: Vesktop came out in the softened palette pink, ZapZap in the palette green. The tint was never skipped.

**Decision:** `[bar.tray] tint = "primary"` was made the **default (you)** (since replaced by `spread`, below): every tinted tray icon (bar, menus, submenus, the glyph fallback) is drawn in `Theme.primary`, softened by `tint_strength`, detail kept. This is the accent maths with a fixed target; a grey icon's mean lands on it. It follows a wallpaper scheme change, because the colour is a binding to the role. `accent` (062), `shade` and `palette` stay as options.

**Flaws:**
- Every app looks alike in one colour; icons are told apart by shape only.
- A light primary with a white logo: the logo can only be as light as the text role, so contrast inside the icon is lower at `tint_strength` 1.0.

## Group entries
**Decision:** a `[[bar.tray.groups]] items` entry matches a tray item when it is:
- the exact tray id (as before), or
- the same **app key** as the item's id or title. Both sides are normalised (`shell/modules/bar/trayMatch.js`): lower case; no `.desktop`; no Electron/Chromium `_status_icon_<n>`; no trailing `-<n>`/`_<n>`; a reverse-DNS id's last part; spaces and `_` as `-`; no `-desktop`. So `"signal-desktop"`, `"Signal"` and `"Signal_status_icon_1"` are all `signal`, `"teams-for-linux"` matches "Teams for Linux_status_icon_1", and `"com.rtosta.zapzap"` matches "ZapZap"; or
- a **glob** (`*`, `?`, any case) over the id or the title.

An item goes to the first group naming it (before, it could show in two). The order inside a group follows the first entry naming each item.

**Inferred:** no PID → desktop-file lookup. Quickshell does not expose an SNI item's owner, and the daemon never sees tray items. The key is a name heuristic that covers Electron, Qt and reverse-DNS ids.

## Moving items by hand (TM1, built; TM2 option)
**Decision:** right-click (pinned menu) shows Spectra's own footer under the app's entries: "Move to group" with the current group. It unfolds a radio list of the config's **named** groups and "No group", plus "Use config" once the item was moved by hand; then the tray id caption as before. A pick is stored by app key in `$XDG_STATE_HOME/spectra/tray-groups.json` (`{"version":1,"placed":{"signal":"chat"}}`), never in config. The config's groups stay the defaults. A stored group that no longer exists in the config is ignored. Mockup: `docs/designs/mockups/TrayMove.dc.html`. TM1 (built, recommended) and TM2 (drag between pills, not built) are named TM, not TG, because TG1–TG5 are 050's group looks.

**Flaws:**
- The app key is a guess: two apps whose ids normalise alike share placements and entries, and an id like "org.kde.foo.app" becomes "app" (use a glob or the exact id there).
- Only named groups are targets: unnamed config groups can't be picked, and no new group can be made from the menu.
- The tray menu (and so the footer) has no arrow-key navigation yet; Esc closes it.
- With several bars, one placement applies to all of them (one file).

**Open:**
- TM1 or TM2 (TM2 would be `[bar.tray] move = "drag"`)?
- Should "New group…" be offered in the menu (a name typed in the popout)?
- Arrow-key navigation for the whole tray menu.
- `accent` with a palette scheme could match only the four main accents instead of the nine palette roles. Not built.

## Addendum: spread (TT1 built, TT2, TT3 options; branch `theming-polish`, 2026-11-25)
**Source:** you ("primary" gives every icon the same colour, "accent" keeps each app's own hue family; wish: "the wallpaper gives out more different accent colours that one could use") + inferred (the how). Mockup: `docs/designs/mockups/TrayTint.dc.html` (your wallpaper scheme, your tray, real scale).

**What the scheme has:** a wallpaper scheme (098) has primary, secondary, tertiary (Material, often one hue family: yours are cyan, grey-cyan, light blue) and nine palette roles (Catppuccin hues harmonised towards the primary: different hues, leaning to the wallpaper).

**Built: `[bar.tray] tint = "spread"` (TT1).** The colours (`shell/designs/minimal/spreadColours.js`): the primary, then tertiary and secondary, then again and again the palette role farthest in hue from those picked; each at least 35° in hue from all others, greys (HSL saturation < 0.25) left out. Your wallpaper: primary, tertiary, peach, pink, green, red (six). An app's colour (`shell/modules/bar/traySpread.js`): the FNV hash of its app key picks one; an app whose colour is already taken by an app before it (keys sorted) moves to the next least-used one, so apps differ while colours last, and a colour depends only on which apps are in the tray. Its menu icons take the same colour. Softened by `tint_strength` and detail kept, as primary. Follows a wallpaper change (bindings to the roles).

**Default:** replaced: `spread` (by hue) is the default since the last addendum.

**Options, not built:** TT2 the same colours by tray position (neighbours always differ, an icon changes colour when one before it comes or goes); TT3 tones of the primary turned round the wheel (0, ±60°, ±120°, 180°; even steps, colours the scheme doesn't have).

**Flaws:**
- More apps than colours share colours (yours: nine apps, six colours); an app joining can move one app's colour (its slot was the free one).
- The colour says nothing about the app (a hash); a muted Catppuccin-like spread on schemes that have palette roles; scheme files without palette roles give only one to three colours.
- The app key is the same guess as for groups (two apps that normalise alike share a colour).

**Open:** TT1 as default? TT2/TT3 wanted? A per-app colour pin (`[bar.tray] colours = { signal = "green" }`)?

## Addendum: "Move to group" off by default (2026-11-25)
**Source:** you, after the live test of TM1: "doesn't work and I don't want this either; I care for preconfigured declarative stuff" (the rule "Declarative over click-to-configure" in AGENTS.md) + inferred (setting the picks aside).

**Decision:** `[bar.tray] move_menu = false` is the default. Off: the pinned tray menu is as before 119 (the app's entries, then the tray id), and `tray-groups.json` is set aside (kept, not read for grouping), so only `[[bar.tray.groups]]` decides. `true` brings TM1 back as built. TM2 stays a mockup option. Group entries by app key or glob (above) are unchanged: they are the declarative way.

**Flaws:** a `tray-groups.json` from the test stays on disk, unused (delete it by hand, or turn `move_menu` on and "Use config").

**Open:** why the right click "did nothing" live is not found. What is known: no `tray-groups.json` exists in your state dir, so no pick ever reached TrayPlacement (a pick writes it at once); off-screen (gallery TrayMenu, both bar sides) the footer lays out and unfolds as designed; the right click pins the same popout hover already opened, so the only visible change is the footer. Not reproduced off-screen: the pinned popout's focus grab and input mask while the fold grows (a nested Hyprland would show it). Not worth more while the menu is off; look again if `move_menu` is wanted.

## Addendum: spread matches the icon's own hue (round 2, 2026-11-25)

**Source:** you (live: "spread works as a feature, but I'd prefer it to match the hue of the original icon: Signal is blueish, so the wallpaper's blue … Element is greenish") + inferred (the how). `spread` now matches by hue: `[bar.tray] spread_by = "hue"` (default) | `"app"` (the hash pick above). By hue: each icon (bar and menu entries alike) takes the spread colour nearest its own dominant hue, from the icon analysis TintIcon already caches per icon (colourful pixels only: chroma ≥ 0.1, weighted by alpha, so greys, near-white, near-black and transparency don't count), compared as OKLab hues (in HSL, Element's teal-green sits nearer cyan than green); grey or one-colour-dark icons (Steam) take the primary. Two apps may share a colour (hue first). The set is wider: ≥ 20° apart, at most 10 (your wallpaper: primary, tertiary (its blue), peach, pink, green, red, mauve, yellow). Spread colours keep their own saturation (only the lightness follows `tint_strength`), so they are the scheme's accents, not muted ones. **accent vs spread:** accent snaps to the nearest of nine palette roles and mutes it towards the bar's grey, so icons stay close to their own colour; spread snaps to fewer, farther-apart accents of the wallpaper scheme at full saturation. Checked in the gallery with your theme.json: Signal, Bitwarden, Nextcloud, Teams → tertiary (blue); Element, ZapZap → green; Vesktop → pink; Steam → primary. Flaws: an icon halfway between two set colours can flip with a new wallpaper; Teams' purple lands on blue (nearer than mauve in OKLab with this set).

**Default (you, 2026-11-25, after the hue-matched spread: "that's what I want"):** `[bar.tray] tint = "spread"` with `spread_by = "hue"` is the default; `primary`, `accent`, `shade` and `palette` stay options. Checked also with the shipped Catppuccin Macchiato scheme file (not a wallpaper): the set is blue (primary), mauve (tertiary), yellow, green, pink, teal, red; in the gallery Signal, Bitwarden, Nextcloud and Teams come out blue, Element teal, ZapZap green, Vesktop pink, Steam the primary.

**Addendum (126, you 2026-11-25):** `tint = "palette"` is removed ("a worse version of spread"): code (TintIcon's palette branch, its shader path and per-accent analysis), config value, docs and gallery rows; a config still using it gets a `spectra config check` error naming `spread`. New `tint = "none"`: every bar and menu icon exactly as the app ships it. Kept: spread (default), shade, primary, accent.
