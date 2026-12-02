# 062 Tray: theme the menu icons and the bar icons
Status: done · Source: you ("systray theme override also for icons in menu/submenus", picked "glyphs + tint, also the bar icons"; later live feedback on the tint, see Tint) + inferred

**Decision:** Tray icons follow the theme instead of each app's own colours, as the tray mockups showed (`docs/designs/mockups/TrayPopout.dc.html`, `TraySubmenu.dc.html`: Material Symbols glyphs in the text colour).

**Menu icons:** `[bar.tray] menu_icons = "glyphs"` (default) | `"tint"` | `"app"` (today's look). These apply to menus and submenus, in both submenu modes (050).
- `glyphs`: an entry gets a Material Symbols glyph in the entry's text colour, dimmed when disabled.
  - **Lookup order (inferred):** first the entry's icon name (freedesktop names such as `document-open` → `folder_open`, `application-exit` → `logout`), then keywords in its label ("Quit"/"Exit" → `logout`, "Settings"/"Preferences" → `settings`, …).
  - **No match:** the app's icon, tinted (as `tint`).
- `tint`: the app's icon recoloured to the theme (see Tint), exactly as the bar's tray icons.
- `app`: the app's icon as sent.

**Bar icons:** `[bar.tray] recolour = true` (default) | `false`. The tray icons in the bar are recoloured to the theme, like Caelestia's `bar.tray.recolour`. No glyph lookup in the bar: tray items name app icons, not actions.

**Tint:** `[bar.tray] tint = "accent"` (default) | `"shade"` | `"palette"`, and `tint_strength = 0.6` (0.0–1.0). One shared path (`TrayIconImage`) draws every tinted tray icon in the bar, the menus and the submenus, with the same mode, strength and colour: `menu_icons = "tint"`, the glyphs fallback and `recolour`.
- `accent` (you: "crisp icons with my theme, like shade, but the most prominent colour's hue matches a theme colour"): the icon's dominant colourful hue picks the nearest theme accent, and the whole icon is drawn in that accent the shade way. Detail is kept, the main colour lands on the accent, and a white logo stays lighter. An icon with no colourful main hue (grey, white, symbolic) gets the shade colour.
- `shade`: the whole icon in the bar's muted icon colour, detail kept (after Caelestia's Colouriser: the main colour lands on the target, lighter and darker parts stay so).
- `palette` (you: "map the icon's colours onto the theme's"): each colour onto the nearest theme palette role (047 addendum), greys onto the neutral roles.
- `tint_strength` (you: accent "glows a little too much"): how much of the accent an icon gets (accent, palette). 1.0 is the full accent; lower is less saturated and darker, towards the bar's muted icons.
- A flat one-colour silhouette was built first and **dropped by you (2026-11-20: "its stupid")**. `tint = "flat"` is now a config error.

**Inferred:** the new looks are the defaults (the rule: your pick becomes the default; `app` and `recolour = false` keep today's look). The glyph table is one shared, data-only file, so other places can reuse it.

**Flaws:**
- **`accent` and `shade` lose hue-only differences inside one icon:** a multi-colour logo becomes one hue with brightness steps, and a red and a green part of the same brightness come out alike. With ties (four equal quadrants) the picked accent is arbitrary.
- **`palette`: hues between two roles can jump** (an app colour halfway between green and teal goes to one or the other), and **many-hued icons look busier** than in `accent`. Each colour region lands exactly on its role, so a white logo on a light accent has less contrast than in the original. Dark parts go to the dark surface roles and nearly vanish on dark panels (as they already do untinted).
- **Nothing is lighter than the text role,** so a white logo on a light accent has limited contrast at high `tint_strength`.
- **Labels are matched in English only.** Menus in other languages fall back to the tinted app icon.
- **The glyph table can guess wrong** (a "Close" that hides a window shown as quit). It stays small and is easy to extend.
- **Images sent as pixmaps** (not by name) can only be matched by label.
- **A committed binary:** `tint.frag.qsb` is generated but committed (Quickshell loads the tree as is). The package rebuilds it from the `.frag`; in the repo, `tools/shaders/build.sh` must be run after editing the shader.

**Open:**
- a per-app opt-out (e.g. `recolour_skip = ["<tray id>"]`), if one icon reads badly when tinted.

**Built (2026-11-20): rulings (inferred, overrule freely)**
- **Icon URLs Quickshell 0.3.2 gives** (src/dbus/dbusmenu, core/iconimageprovider): an icon-name entry is `image://icon/<name>`, plus `?path=<IconThemePath>` when the app sets one; an icon-data entry is `image://qsimage/<id>/<n>`; a tray item's pixmap is `image://qspixmap/<id>/<n>` (the number changes with the pixmap). The name is cut at `?`; a path-like name uses its base name; a `-symbolic` suffix is dropped. No other prefix stripping (too many wrong guesses, e.g. `user-available`).
- **Glyph table:** `shell/modules/bar/MenuSymbols.qml` (singleton, data only): ~50 freedesktop names, then label keywords in order (quit/exit/log out → logout, log in, settings/preferences/configure/options, about, help, folder, browser/website, pause, resume/play, sync, (un)mute, hide/show, restart/reload/refresh, account, notifications, open → open_in_new). "Pause sync" is pause, not sync. Status words (Online, Away) are not matched: their coloured dots fall back to the tinted icon.
- **Glyphs only for entries that have an icon:** iconless rows stay iconless, so the icon column rule (050) is unchanged.
- **Disabled:** glyphs take the entry's dim text colour (`Theme.outline`). App icons, tinted or not, dim by opacity; otherwise a menu icon is drawn exactly as in the bar.
- **One colour for bar and menus:** `Look.trayTintColor` (= `Look.barIconColor`) is the shade colour and the muted end of `tint_strength`. Before, the menu used the entry's text colour (onSurface, or onSurfaceVariant in submenus); it was unified on your request.
- **Rendering (GPU; after "looks even more blurred"):**
  - `blocks/TintIcon.qml` shows the icon as an Image rasterised at its exact device-pixel size (`sourceSize` = size × devicePixelRatio).
  - The recolour is a layer effect at that texture size: our own fragment shader `blocks/shaders/tint.frag` → `tint.frag.qsb` (qsb from qt6.qtshadertools; `tools/shaders/build.sh`; the dev shell has qsb, and the package rebuilds the .qsb).
  - A hidden 48 px Canvas only analyses the icon once: mean, range, dominant hue, per-group brightness. It is never shown. Analyses are cached per URL and theme hues (`blocks/tintcache.js`, 256 entries).
  - The earlier Canvas → BMP pipeline is gone.
  - Gallery check (sharpness strip, 1x and `GALLERY_SCALE=2`): as-sent, untinted, accent, shade and palette cover the same pixels (287 each at 1x, 1129–1134 at 2x).
  - **Crisp at scale 1 (your monitors; after "still a little bit not crisp"):** at whole device pixels nothing filters: the Image's `smooth` and `layer.smooth` are off (only a fractional scale turns them on), the texture is exactly the item's pixel size, the source is rasterised at that size, and the bar and the menu place the icon at whole pixels (no `anchors.centerIn` half pixels). The shader keeps alpha unchanged. Gallery page `TintAlpha` (transparent PNG): the alpha of untinted, accent, shade and palette against an untinted IconImage at the same spot, max difference 0 for all three icons.
- **Gallery backend:** `tools/gallery/render.sh` runs qs on a private Xvfb (`-displayfd`, Mesa llvmpipe, `QT_QPA_PLATFORM=xcb`, temp XDG_RUNTIME_DIR and XDG_CACHE_HOME), so shaders render as on the desktop. It falls back to the offscreen software renderer, with a warning, if Xvfb is missing (the dev shell has it). `GALLERY_SCALE` sets QT_SCALE_FACTOR.
- **Brightness** is luma (Rec. 601), not HSL lightness (HSL calls pure red and green equally light). **Colourful** means chroma (max − min) ≥ 0.1.
- **Accent maths:**
  - The dominant hue is the strongest 10° bin (weighted by alpha × chroma) with its neighbours, averaged on the circle, and counts only when colourful pixels are ≥ 15 % of the icon.
  - The accent is the role nearest that hue. Roles match by fixed hues per role name: red 0, peach 25, yellow 52, green 130, teal 182, sky 200, blue 222, mauve 275, pink 325 (app greens at 140–150 count as green, not teal). With only the four fallback accents, their own hues.
  - The target is the accent softened by `tint_strength`: saturation moves towards the muted icon colour's, and lightness towards 0.15 below the darker of the two.
  - Lightness = target + (pixel luma − the dominant region's luma) × 0.7, clamped between 0 and the text role's lightness.
  - The dominant region's luma is the mean inside the heaviest 1/32 luma bin, so a flat main region lands exactly on the target. Checked at strength 1.0: sky, green, red, blue and yellow all exact.
  - Default strength 0.6, picked from the gallery strip (1.0 / 0.75 / 0.6 / 0.5 beside the bar's own glyphs): colours stay recognisable but calmer.
- **Shade maths:**
  - Hue and saturation come from the muted colour.
  - Lightness = centre + (pixel luma − icon mean luma), with the mean alpha-weighted.
  - The centre is the colour's lightness moved 30 % towards the icon's own mean, then shifted so the darkest and lightest parts fit between 0 and the text role's lightness (squeezed when the range is larger).
- **Palette maths:**
  - A colourful pixel joins the role nearest by hue (fixed role hues, as above) and takes that role's (softened) hue and saturation.
  - Each group's dominant brightness gets the role's lightness exactly. Other brightness moves it by half the difference, at most 0.12, capped at the text role's lightness.
  - Greys go onto the ramp surfaceContainerLowest, surface, surfaceContainerHighest, outline, onSurfaceVariant, onSurface by luma: within 0.35 of a stop it is exactly that role (white is onSurface); between stops it is interpolated.
  - Without palette roles: the four accents, and a hue more than 43° from all of them counts as grey.
- **Gallery:** page `TrayIcons`.
  - Boards: glyphs + accent (default), tint + accent, app without recolour, tint + shade, tint + palette, tint + accent with the inline Apps submenu open.
  - App icons like Bitwarden, WhatsApp, Teams, Signal, a red/blue VPN, a green check, Discord, a four-colour logo, a cloud, a dark line icon, red and green dots.
  - A sharpness strip (1x, 2x) and a `tint_strength` strip.
  - `tools/gallery/icons/` serves fake theme icons through `?path=`.
