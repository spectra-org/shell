# 054 OSD: rings, no oval pill
Status: done · Source: you + inferred

**Decision:** The minimal design's OSD (041, 048 O1) gets the ring look as default (you: "the circle ones as default"), and loses the fully rounded pill around it (you: "weird oval shape around its components"). Picked on the canvas's OSD page, 2026-11-19.

**Look:** `[osd] look = "drawer"` (default since acceptance, below) | `"discs"` (OR2) | `"card"` (OR1) | `"bare"` (OR3) | `"sliders"` (O1). Replaces 048's `osd.look` (O1–O5).
- `discs`: one ring per value (volume, mic, brightness), its symbol in the middle; every ring sits on its own round disc in the surface colour with a soft shadow; no shared background.
- `card`: the same rings on one rounded card (`radiusLarge`, not full).
- `bare`: rings and symbols only, no background.
- `sliders`: today's thick sliders with the icon under each, on the same rounded card as `card`.
- **Colours:** as today: volume primary, mic tertiary, brightness secondary; muted: the off symbol (`volume_off`, `mic_off`) and the ring in the quiet colour.
- **Orientation:** as 048: a column on a left or right edge, a row on the top or bottom (`osd.orientation`). Rings are a bit smaller in a row (inferred: 44 px instead of 56).

**Use (inferred):** as today: wheel over a ring changes its value, a click on volume or mic toggles mute. A ring has no drag (sliders keep theirs).

**Show on hover (you: "appear when hovering mouse where it would appear like caelestia does"):** `[osd] hover = true` (default). A strip on the screen edge where the OSD sits (inferred: 1 px wide, as tall as the OSD) shows the OSD while the pointer is on it; it stays while the pointer is on the OSD and hides `hide_delay_ms` after it leaves both. On the OSD's monitors only (041 `monitor`). Not while a fullscreen window has the monitor (inferred: games).

**Drawer, default (you: "i dont want the thing to float … pop out of the monitor like launcher does and like caelestia does"):** `[osd] look = "drawer"` (new default): the rings (symbol in the middle, number while changing) on one surface joined to the screen edge with curved inward corners, like the launcher's drawers (051), sliding out of the edge and back in (Caelestia's motion). In a row on the top or bottom edge, a column on a side. `discs`, `card`, `bare`, `sliders` stay as alternatives.

**Hover follows the pointer, not focus (acceptance fix):** with `monitor = "focused"` or `"all"` every monitor gets the strip on its free edge, and hovering it shows the OSD on that monitor, whichever is focused (it showed nothing: the strip was only on the focused monitor, and a strip mapped under a resting pointer gets no enter). With a `monitors` list only those get it. Changes still show on the focused monitor as before.

**Number while changing (you):** in the ring looks the symbol fades to the percentage while the value changes (wheel, keys, any change while the OSD shows), and back 1 s after the last change.

**Hover strip on shared edges (acceptance fixes):** an edge another monitor touches is crossed on the way over (it showed the OSD on every crossing from DP-1 to DP-3), and leaving it out left your middle and left monitors without hover (you). So there the strip is 4 px wide (no screen edge stops the pointer) and shows the OSD only after the pointer rests on it 300 ms; crossing is faster. A free edge keeps the 1 px strip that shows at once.

**Flaws:**
- **The hover strip takes the pointer** in its 1 px: a scrollbar or window edge exactly there gets no clicks in that band. `hover = false` turns it off. On a shared edge the band is 4 px.
- **Rings show the value less exactly** than a slider; there is still no number (048).
- **`bare` can disappear** on a busy wallpaper.
- **No drag on rings:** setting an exact value needs the wheel.

**Open:**
- none.

**Later:** a screen border frame like Caelestia's (about 10 px around each monitor); its edge would be the hover zone, which is why hover feels better there (you, 2026-11-19: "still real bad but it works"; parked).

**Built:**
- `[osd] look` (core `OsdLook`, default `discs` at first, `drawer` since acceptance) and 048's `[osd] orientation` (core `OsdOrientation`: `auto` | `vertical` | `horizontal`, not built before) are enums: an unknown value is a config error. Both go out in `state.osd` (additive).
- Shell: `OsdPanelContent` draws all four looks from the blocks (Surface, Ring, Icon, Slider) and the `osdRing*`/`osdCard*` Look tokens (ring box 56, in a row 44; 4 px stroke; card `radiusLarge`, `space.md` padding). The old pill tokens (`osdPadSide`, `osdPadEnd`, `osdGap`) are gone.
- `auto` resolves in the shell from the OSD's spot. The spot is still always the right edge (there is no OSD position setting yet), so `auto` is a column for now; `horizontal` makes a row at the same spot.
- `sliders` keeps today's side-by-side vertical sliders at an edge (the mockup stacked them in a column, taller than a screen with three); in a row they are horizontal, the icon before the track.
- Muted: `volume_off` / `mic_off` and the ring (or slider) and symbol in `outline`.
- Gallery: `tools/gallery/render.sh <out> all Osd` (four looks, column and row, muted).
- Show on hover: `[osd] hover` (bool, default true; missing in an old state reads as true) is in `state.osd`. `OsdHoverStrip` is one 1 px transparent layer window per screen: overlay, `exclusiveZone` 0, namespace `spectra-osd-hover`, no keyboard focus, on the OSD's edge, as tall as the OSD and centred like it. It is mapped only while `Osd.hoverOn(screen)` holds (hover on, the OSD belongs on that monitor, no fullscreen window) and the OSD has rows. Entering it shows the OSD at once. `Osd.hoveredStrips` keeps the OSD up like `hoveredPanels` does, and it hides `hide_delay_ms` after the pointer leaves both.
- Fullscreen check: Quickshell's `HyprlandWorkspace.hasFullscreen` for the monitor's active workspace, or for its open special workspace (bar `Specials`). It is not checked live with a real fullscreen window. Whether Hyprland's maximize counts as fullscreen there is unverified; Caelestia counts only `fullscreen > 1`.
- `OsdPanelContent` works its size out from the Look tokens, not from its Grid. A hidden window doesn't lay out, and the strip needs the OSD's size while the OSD is hidden. The gallery renders are unchanged to the pixel.
- `OsdPanel` and the strip take `screenName` from the Variants model. Reading `screen` in their `visible` bindings gave binding loops when the windows mapped.
- Reference: Caelestia (GPL-3.0) shows its OSD on hovering the same spot through its full-screen drawer window (`modules/drawers/Interactions.qml`). This is an own strip, not a port.
- Drawer (acceptance): `OsdLook::Drawer` is the default. `EdgeDrawer.qml` is the launcher drawers' logic from `LauncherFrame` for any edge. It uses `JoinedShape` with concave fillets of `radiusNormal` along the edge (`osdDrawerFillet`), outer corners `radiusLarge` (`osdDrawerRadius`) and the bar's surface colour. It grows out of the edge with `SpatialAnim` and goes back with `SmallAnim`, the content sliding with the outer edge. With a floating bar (outlined) it floats `barMargin` off the edge, rounded, and slides in whole, as the launcher does. In the drawer look `OsdPanel` sits flush on the edge, sized to the drawer plus its fillets. The mask is the drawer box, and it stays mapped until the drawer is back in. The rings use the card's padding and gaps, with the number crossfade as in the other ring looks. Gallery: `OsdDrawer` page (right edge column, top edge row, muted, numbers), on the launcher pages' desktop tone.
- Hover per monitor (acceptance): `Osd.hoverOn` no longer depends on focus. With `monitor = "focused"` or `"all"` (or a spec matching nothing) every monitor gets a strip on its free edge; with a list only those. `Osd.hoverScreen` records which strip showed the OSD, and `visibleOn` shows it there. A change while the OSD is down shows it on the targets (focused) as before. A change while a hover has it up (the wheel on a ring) keeps it on the hovered screen, and hiding clears `hoverScreen`. Checked in a temp shell on your layout: only DP-3 gets a strip.
