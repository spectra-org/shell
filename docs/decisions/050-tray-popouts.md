# 050 Tray: Caelestia-style groups and hover popouts
Status: done · Source: you + inferred

**Decision:** The tray works like Caelestia's (you: "really love how Caelestia's approach is there"). It replaces the tooltip and the separate right-click menu (036) with a popout that grows out of the bar.

**Tray look (you: "I don't like how grouped/non-grouped are styled and spaced"; picked on the canvas's Tray page):**
- `[bar.tray] look = "pills"` (default, TG4) | `"divider"` (TG1):
  - `pills`: each group is its own pill, with a gap between them. There's no outer pill.
  - `divider`: one pill for the whole entry, with a thin line between groups.
- Icons are evenly spaced on the scale (048).
- **Collapsed groups** (036) show a small chevron instead of the "+N" pill. A click expands the group in place, with animation, and the chevron turns.
- **Idle items:** passive tray items (SNI status Passive) stay hidden, like Caelestia (inferred).

**Popout (you: "the menu appearing on hover as part of the bar sticking out neatly"):**
- **Opening and closing:** hovering a tray icon opens its menu as a popout beside the bar, centred on the icon. Moving to another icon switches it; leaving both the icon and the popout closes it after a short delay (inferred: 300 ms).
- **Shape:** the popout is drawn in the bar's surface colour, joined to the bar's edge with curved inward corners, so it reads as part of the bar. It grows out with Caelestia's motion values (044, 046).
- **Menu:** the app's own menu entries, with icons, disabled entries dimmed and separators. Clicking an entry runs it and closes the popout.
- **Submenus (you, canvas Tray page):** `[bar.tray] submenu = "title"` (default, SM3) | `"inline"` (SM2).
  - `title`: the list slides over, under a row with the submenu's name and a small back arrow in front.
  - `inline`: the row unfolds its entries underneath, indented on a guide line, and its chevron turns down.
- **Header:** none (you: "its ugly sometimes"). The tray id, which 036's config needs, shows as a small footer only when the popout was opened by right-click; nothing on hover. In `title` mode the submenu row with the back arrow stays (navigation).
- **No menu:** an app without one shows just its name (one muted line, inferred).
- **Clicks on an icon:** left activates, middle does the secondary action (036), right opens the popout at once (for touch and to pin it open, inferred).

**How (inferred):**
- **Separate window:** the popout is its own layer window beside the bar on the same monitor. Only the popout shape takes input. The bar window is unchanged.
- **Reusable:** the popout mechanism is a design component (`BarPopout`) that any bar entry can use later.
- **Placement:** it follows the bar edge (left or right) and the bar style. A flush bar joins with curved corners; a floating bar (outlined style) gets a popout that floats beside it with the same gap.

**Built (2026-11-19, rulings while building):**
- Esc closes only a popout pinned by right-click (it then takes the keyboard; a click outside closes it too). A hover-opened popout never takes the keyboard, so it can't steal typing from the app; it closes by moving away. A layer window gets no keys without keyboard focus, so Esc on hover isn't possible.

**Flaws:**
- **No soft "blob" stretching:** Caelestia's comes from its own compiled plugin (`Caelestia.Blobs`), which spectra doesn't use. The joined shape and its growth animation are plain QML.
- **The popout opens by hover,** so moving the mouse across the tray flashes menus. The 300 ms close delay and switching on hover keep it calm, but it is busier than a click menu.
- **Keyboard:** the popout has no keyboard navigation in this step. Menu entries work with the mouse; Esc closes it.
- **A popout tall enough to pass the screen edge is moved up** and loses the centred alignment. Very long menus scroll.
- **The separate window can lag a frame** behind the bar while it animates in.

**Open:**
- none.

**Later:** popouts for the other bar entries (audio, weather, clock, workspaces), as Caelestia has.
