# 048 Minimal design: styles, variants, placement
Status: done (step 1) · open (steps 2 and 3) · Source: you (mockup canvas, 2026-11-18) + inferred

**Decision:** The minimal design gets a real look (you: "more or less like Caelestia, but a little more minimal; the colour theme most importantly"). The look options for each piece were picked on the mockup canvas (its boards are in `docs/designs/mockups/`). The codes below (W4i, K1 …) refer to it.

**Styles (you: "have them all be realised as different themes"):**
- `[look] style = "filled"` (A, Caelestia lighter, default) | `"outlined"` (B, floating) | `"flat"` (C, quiet).
- A style is only a set of defaults: shape (rounding, fill or outline, shadow), the bar (flush or floating), density, and one variant per piece.
- Colours come from the scheme (047), independent of the style.

**Variants (you: "I want it all in almost all combinations, very configurable"):** every piece has its own setting, which overrides the style. You've seen and liked every variant; none is dropped, including the ones you liked least.

| Piece | Setting | Variants | Default |
|---|---|---|---|
| Text fields | `field` | I1 tonal pill, I2 outlined with label, I3 underline, I4 inset, I5 tint, I6 command bar (launcher) | A I1, B I2, C I4 |
| Buttons | `button` | K1 filled pills, K2 outlined, K3 text, K4 compact, K5 joined | K1 (you) |
| Workspaces | `bar.workspaces.look` | Caelestia layout (canvas Workspaces page, you 2026-11-19): `dots` WS2, `numbers` WS1, `numbers-merged` WS3, `dots-merged` WS5 (WS3 with dots); the older W1–W6, W1i, W3i, W4j–W4l later | `dots` (WS2) |
| Window icons | `bar.workspaces.icons` | `symbols` \| `app` \| `off` | `symbols` |
| Notifications | `notifications.look` | N1–N6, N8 | A N5, B N2, C N3 |
| Critical | `notifications.critical` | N7a filled, N7b tinted, N7c banner, N7d halo | N7a (you: a and b best) |
| OSD | `osd.look` | replaced by 054 (OR1–OR3, O1) | `discs` (OR2) |
| Launcher | `launcher.look`, `launcher.position` | replaced by 051 (LS1/LS2, LP1–LP5) | `tint`, `bottom` |
| Media | `media.look` | M1–M4 (panel and widget each) | M1 |
| Weather | `weather.look` | X1–X4 (widget, bar, lock each) | X1, bar X2 |
| Lock password | `lock.password` | P1–P4, with P5's states always | P1 |
| Bar clock / tray / volume | `bar.clock`, `bar.tray`, `bar.audio` | C1–C4, Y1–Y3, V1–V3 | C1, Y1, V1; audio replaced by 052 (`output`) |
| Wallpaper picker | `wallpaper.look` | WP1–WP6 | WP1 |
| History | `history.look` | H1–H3 | H1 |
| Gaming stats | `stats.look` | S1–S3 | S2 (you: "love those graphs") |
| Font | `font` | T1 Rubik, T2 Inter, T3 Manrope, T4 Geist | Rubik |

**Rules for every variant:**
- **A text field is one colour.** The typed text never has a background of its own (you).
- **Clock digits are fixed-width** in every font (`tnum`), so the time never shifts (you).
- **The OSD's orientation follows its spot** (you): vertical on a left or right edge, horizontal on the top or bottom. `osd.orientation = "auto"` (default) | `"vertical"` | `"horizontal"`.
- **Wallpaper pickers** (you):
  - Every design has a search field next to scrolling, and the desktop always previews live (Enter keeps it, Esc undoes).
  - The target is all monitors by default, with a switch for the focused monitor or a chosen set.
- **Icons:** Material Symbols Rounded. Apps' own icons come from your GTK icon theme (045).

**Placement (you: "positioning configurability inside components and where the components live"):**
- **Where:** the bar on any edge. Popups, OSD, widgets and panels on a 3 × 3 grid of spots per monitor, plus a margin. Several widgets per monitor.
- **Inside:** each piece has named parts you can reorder or turn off. For example the notification icon left, top or off, buttons below or inline, and the media cover left, top or behind. Bar entries keep their existing per-monitor order.

**How (you: "modular, not so much repeated code"):**
- **Shared building blocks** in the minimal design: Surface, Field, Button, IconButton, Slider, Ring, Chip, Icon and Card (with named slots). Every variant is a configuration of these blocks, not a copy. W1 and W4i, for example, are one workspace component with different settings.
- **One style token set** (rounding, borders, shadows, spacing, density) per style, read through a `Look` singleton next to `Theme` (047). Pieces read tokens, never fixed values.
- **The motion values** are Caelestia's (044, 046), and shared.
- **Config and state:** the daemon checks every look setting and publishes the resolved values in `state.look` (additive), like `bar`.
- **Fonts:** Rubik, Inter, Geist and Material Symbols ship with spectra from nixpkgs. Manrope isn't in nixpkgs, so it's fetched from Google Fonts at build time (inferred).

**Build order (inferred):**
1. Foundation: 047 colours, the `Look` tokens, the building blocks, fonts, and the three styles. Every piece gets its default variant.
2. The other variants, a few pieces at a time.
3. New behaviour the mockups showed:
   - the L3 calculator line and L4 Alt+number keys
   - the Y2 tray overflow
   - P1's Caps Lock hint and P3's picture
   - P5's tries left
   - H2 search and H3 filters
   - S2's history
   - WP2 folders, the live preview and the monitor switch (all pickers)
   - N6 grouping and N8 progress

   Each gets a small decision of its own.

**Step 1 built (2026-11-19, rulings while building):**
- S2's history is kept in the shell (60 samples, one every 2 s, so about 2 minutes), because S2 is the default and its graph needs it. A history kept by the daemon stays in step 3.
- The lock's password pill (P1) has a go button that does the same as Enter; the wrong-password message sits under the pill and stays while you retype. No Caps Lock hint yet (no Caps state; step 3).
- No countdown line on popups yet: the daemon doesn't send the popups' deadlines (step 3).
- The OSD shows no numbers (O1 has none); mute shows as the off icon.
- In step 1 the three styles differ by tokens only (shape, fill or outline, bar flush or floating, spacing); their own default variants come in step 2. Manrope comes later.

**Flaws:**
- **Very large.** About 75 variants. Until step 2 is done, only the defaults exist.
- **Combinations get tested by sight, not by machine.** There are no QML tests (gaps.md), so a bad mix (for example I4 inside an outlined B surface) shows up only on screen.
- **Placement and part order make config long.** The style defaults keep a short config working.
- **Four bundled fonts** plus the icon font grow the install by about 16 MB (Material Symbols alone is 15 MB).
- **Several variants show data spectra doesn't have yet.** The step 3 items need decisions, and a variant without its data hides that part.
- **The mockups are stills.** Motion for each variant is decided while building, using Caelestia's values.

**Open:**
- none.

**Later:**
- A general layout system for complex UIs, such as a calendar or dashboard (you: "some kind of layout configuration at some point").
- Light mode.
- Weather-reactive designs (043).
