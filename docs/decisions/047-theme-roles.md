# 047 Theme: colour roles, one scheme
Status: done · Source: you + inferred

**Decision:** 019 made concrete (you: "theme roles, one scheme", "color theme should be applied most importantly"). Designs use named colour roles only, never colour values. One scheme file sets the roles.

**Roles (inferred):** Material 3's names, as Caelestia uses them:
- `primary`, `onPrimary`, `primaryContainer`, `onPrimaryContainer`
- `secondary`, `onSecondary`, `secondaryContainer`, `onSecondaryContainer`
- `tertiary`, `onTertiary`, `tertiaryContainer`, `onTertiaryContainer`
- `surface`, `surfaceContainerLowest` … `surfaceContainerHighest`, `onSurface`, `onSurfaceVariant`, `outline`, `outlineVariant`
- `error`, `onError`, `errorContainer`, `onErrorContainer`, `shadow`, `scrim`

These replace 019's placeholder names (`hero`, `support` …). The alert colour (011) is `error`.

**Scheme:**
- `[theme] scheme = "catppuccin-macchiato"` (default). One JSON file per scheme, mapping each role to `#rrggbb`.
- spectra ships `catppuccin-macchiato`: the real Catppuccin Macchiato palette mapped to the roles (you: "you didn't apply the catppuccin macchiato theme at all" — the first version copied Caelestia's Material colours generated from it). Surfaces: crust, mantle, base, surface0, surface1; text and subtext0; primary blue, secondary lavender, tertiary mauve, error red; the containers are those accents blended into base.
- Your own schemes go in `~/.config/spectra/schemes/<name>.json`, and a name found there wins over a shipped one.

**How (inferred, "domain driven"):**
- A daemon module `crates/theme` loads and checks the scheme: every role present, every value `#rrggbb`. It publishes the roles in `state.theme` (additive).
- A bad or missing scheme logs the reason and falls back to the shipped default.
- The scheme source sits behind one interface. A wallpaper-derived source (019, Material You like Caelestia) becomes a second adapter later, with no design change.
- The shell's `core/Theme` singleton holds the roles, with the shipped default built in for when the daemon is down.
- The area picker's fixed Caelestia colours (044) switch to roles.

**Darker surfaces (you, 2026-11-20: "prefer it having darker bg color like game mode has"):** `surfaceContainer` (bar, panels, popouts) is Catppuccin's mantle `#1e2030`, the colour game mode's panel had; `surfaceContainerLow` (game mode's panel) moves to crust `#181926`, so its cards still stand out. Before: `#2c2f45` (not a Catppuccin colour) and `#1e2030`.

**Flaws:**
- **The Material 3 names tie the role list to Material.** A later LCARS design has to map its own look onto them.
- **The containers (primaryContainer, errorContainer …) are blends,** not palette colours: Catppuccin has no container shades.
- **Changing the scheme needs a config edit.** There's no picker or CLI yet.
- **No contrast check:** a hand-written scheme can be unreadable (019's flaw, which still stands for wallpaper colours later).

**Open:**
- none.

**Later:** wallpaper-derived schemes, `spectra theme set <name>`, light mode.

**Addendum (2026-11-20, for 062; you: palette "green came out blue"): optional palette roles.** A scheme may also define `red`, `peach`, `yellow`, `green`, `teal`, `sky`, `blue`, `mauve`, `pink` (`#rrggbb`), named hues for recolouring app icons (062 `tint = "palette"`). They are optional: a scheme without them stays valid (062 then falls back to primary, secondary, tertiary and error); one that has a bad value falls back to the shipped scheme with a log line, like a bad required role. The shipped catppuccin-macchiato has Catppuccin Macchiato's own values. State: `state.theme.colours` carries the ones the scheme has; Theme.qml exposes them (`Theme.red` …, `Theme.paletteNames`, `Theme.accents`). Flaw: designs must not use them for UI chrome (they're for icons), which nothing enforces.
