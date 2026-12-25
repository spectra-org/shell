# 194 A cursor theme in the scheme's colours, live
Status: accepted (you, 2026-12-25: CU2 "Scheme colours", CK1, "keep catppuccin shapes"); built on theming `cursor-theme`, live test pending · Source: you ("mouse cursor custom theme live"; the picks above) + inferred (the rest)

**Today:** Spectra has no cursor code (only the demo recorder picks one). Your cursor is Stylix's (`catppuccin-macchiato-dark-cursors`, 24): fixed, whatever the wallpaper or light/dark. Your `execOnce` passes `stylix.cursor.package.name` to `hyprctl setcursor`, which is `catppuccin-cursors-2.0.0`, not a theme (`stylix.cursor.name` is). Fix that whatever is picked here.

**What can change live (Hyprland 0.57.2 and hyprcursor 0.1.13 sources):**

| Who | Live? | How |
|---|---|---|
| Hyprland's own cursor, and apps that ask it for shapes (cursor-shape-v1) | yes | `hyprctl setcursor <theme> <size>`; a hyprcursor theme is read from disk again at each call, same name too |
| GTK and other apps that draw their own cursor on Wayland | yes, when the setting changes | dconf `cursor-theme`. Hyprland's `sync_gsettings_theme` does **not** do it for a hyprcursor theme (only when it loads an XCursor one) |
| Apps that only read `XCURSOR_THEME` | no; new starts are right if the env names a fixed theme | |
| X11 apps and the XWayland root cursor | no: Hyprland sets it only when XWayland starts, and libXcursor keeps what it loaded | restart the app |
| Flatpak, Steam's container | not covered | |

**Options:**
- **CU1 switch only:** a theming target that switches between prebuilt themes by mode (`variants = { dark; light; }`, like `icons.variants`). Small; follows light/dark, not the wallpaper.
- **CU2 recolour at runtime (recommended):** `spectra-theming` recolours a source theme from theme.json and applies it. Includes CU1's apply path.
- **CU3 recolour at build time from Stylix:** plain Nix, no code in theming; changes only at a switch and a relogin. Not what was asked.
- **CU4 CU2 without XCursor files:** only the hyprcursor theme. No rasteriser, but GTK and X11 apps keep the old look.
- **CU5 a chooser for installed themes in Settings:** runtime click-to-configure, against "declarative"; not proposed.

**Proposal (CU2), in the theming repo** (target `cursor`, off by default; Spectra itself changes nothing):
- **Source:** a theme with SVG hyprcursors and scalable SVGs (catppuccin-cursors has both, any flavour). `cursor.source`, `cursor.size`; Home Manager fills both from `stylix.cursor`.
- **Colours:** the source's known hex values are replaced by base16 roles, as the app icons do (187). Catppuccin's values are Macchiato's own base00/05/07/08…, so with that scheme the result equals today's. Looks: **CK1** text outline (recommended), CK2 accent outline, CK3 accent fill (mockup `docs/designs/mockups/CursorTheme.dc.html`).
- **Output:** in theming's own folder, two slots `share/icons/spectra-cursor-a` and `-b` (hyprcursor: rezip the SVGs; XCursor: rasterise with `resvg`, write the files) and a link `spectra-cursor` to the current one. Each render fills the other slot, then swaps: nothing Hyprland may be reading is rewritten, and the name changes, so GTK reloads.
- **Apply:** `hyprctl setcursor spectra-cursor-<slot> <size>`, then dconf `cursor-theme` (the slot). Only on a settled change, never during the wallpaper picker's preview. Env (`XCURSOR_THEME`, `HYPRCURSOR_THEME`) names `spectra-cursor` once, from Nix.
- **Found by apps:** Home Manager declares links to the three names in `~/.local/share/icons` (theming never writes there itself, 116).
- **Back to yours:** `off` and revert set `setcursor` and the dconf key back to the fallback (Stylix's cursor) and remove the files.
- **Rules it widens:** 132's dconf keys gain `cursor-theme` (same keep-the-prior rule), written by this target only.

**Spike (2026-12-25, throwaway):** catppuccin recoloured to Gruvbox: all 46 hyprcursor shapes rezipped in 9 ms, libhyprcursor 0.1.14 loads the result (incl. the 12-frame `wait`); one hand-written two-size XCursor file loads in libXcursor. Not checked: a live `setcursor` in a compositor, the time to rasterise a whole XCursor set, which toolkits use cursor-shape-v1.

**Elsewhere:** nothing for cursors found in the installed Caelestia shell. Community add-ons recolour Bibata to Caelestia's scheme ([Bibata-Caelestia](https://github.com/dim-ghub/Bibata-Caelestia), [caelestia-material-cursor](https://github.com/rhyden97/caelestia-material-cursor), [caelestia-extras](https://github.com/nyxar77/caelestia-extras), read as search summaries). One report of a crash from rewriting a cursor theme in place ([Ryoku #902](https://github.com/Ryoku-dev/ryoku/issues/902)), hence the two slots.

**Why:** the cursor is the one thing on screen that ignores the scheme.

**Flaws:**
- "Live" is partial: X11 apps (and Proton games' own windows) keep the old cursor until restarted.
- The colour map is per source theme: another theme with other hex values needs its own map, a theme with PNG cursors (the Bibata package in nixpkgs) can't be recoloured this way.
- A generated theme is a derivative of a GPL theme; it stays on the machine, never shipped.
- Before the first render the links dangle: a fresh install needs a render at activation.
- Alternating names means `$XCURSOR_THEME` (the link) and the live setting (a slot) differ.
- Your `hyprctl setcursor` line would override theming's at Hyprland's start: it has to go.

**Picked (you, 2026-12-25):** CU2 (the scheme's colours, wallpaper schemes and light/dark included), CK1 (body the background, outline the text, spinner and help badge the accent), Catppuccin's shapes (catppuccin-cursors from nixpkgs via Stylix, GPL-2.0: credited in theming's THIRD_PARTY.md).

**Built (theming, branch `cursor-theme`; inferred where not above):**
- Target `cursor` (experimental, off unless in `apps`); `[cursor] source size fallback hyprctl`; Home Manager fills `source`, `size`, `fallback` from `stylix.cursor`.
- Source: the theme's `cursors_scalable/` (SVGs + `metadata.json`, links as aliases), not its `.hlc` zips: no unzip needed. Colour map in `theming-core/src/cursor.rs`: every Catppuccin flavour's base/text/lavender/blue/red/maroon/peach/mauve/green → `base00`/`base05`/`primary`/`primary`/`base08`/`base08`/`base09`/`base0E`/`base0B` (inferred: the other badges keep their hue, so "no" stays red; only spinner and help follow the accent, as the mockup shows).
- Output per slot: hyprcursor (stored zips, fixed date), XCursor at the size, 1.5× and 2× (resvg), the SVGs (`cursors_scalable`), aliases as links. Rendered only when source, size or the used colours change, never during the picker's preview.
- Measured (catppuccin-macchiato-dark, 46 shapes, 2.7 MiB): building 7 ms (release, 4 threads; 200 ms debug); a whole pass with the writes 80-100 ms on tmpfs, about 0.5 s on the SSD (one fsync per file, ~350 files). libhyprcursor 0.1.14 loads the result by slot name and through the `spectra-cursor` link (aliases, 12-frame `wait`); xcur2png (libXcursor's format) reads every XCursor file.
- Apply: `hyprctl setcursor spectra-cursor-<slot> <size>`, again at serve's start; dconf `cursor-theme` in `dconf::KEYS` (owner `cursor` in the manifest), also put back after a Home Manager switch (HM's gtk module writes Stylix's name there). Off/revert: setcursor the fallback, then dconf's prior, then the files.
- Home Manager: links `~/.local/share/icons/spectra-cursor{,-a,-b}` to theming's dir, `XCURSOR_THEME`/`HYPRCURSOR_THEME` = `spectra-cursor` (over Stylix's, next login).

**Open:**
1. Live: a real Hyprland's `setcursor` with the slots, GTK 3/4 switching on the dconf name, the Flatpak/portal path (Spectra's settings portal does not carry `cursor-theme`).
2. After `off` the env's `spectra-cursor` link dangles: apps started then get the default X cursor until `on` or a relogin.
