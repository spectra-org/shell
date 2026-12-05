# 159 Files app icon: FI1, a folder in the icon family
Status: accepted (2026-12-04, you: "FI1"); built on `files-icon` (shell, mockup and this decision), `icon` (files), `files-icon` (theming) · Source: you (2026-12-04: the Files icon "doesn't fit the other Spectra app icons"; picked FI1) + inferred (the family's rules as written below, the variants). Mockup: `docs/designs/mockups/FilesIcon.dc.html` (today's icon, FI1–FI4). A private copy: https://claude.ai/artifact/FJZjUn1mhxFT7vPFsHM8bA (convenience only). Extends 139 (IR4) and 124 (themed icons).

**The family's rules (139, IR4, written down here):** a 128 × 128 canvas; a 112 tile at 8,8, radius 28, the surface fill with a 2 px rim; the glyph drawn in the 128 box and scaled 0.64 onto the tile (about 60 % of it, centred); two flat fills, no strokes on the mass: the mass in ink (primary), one distinct part in accent (tertiary), set apart by a clear gap; bold rounded shapes (radius 12–16 on bodies, 3–5 on small parts), details as `evenodd` cut-outs; plain SVG only (no masks, clip paths); each icon is a 124 template (tile, rim, ink, accent slots) and the packaged file is that template filled with Catppuccin Macchiato.

**What was wrong:** today's icon was inverted (a blue tile, the glyph a dark cut), had no rim, a 64 box with a rounder corner, one colour, 3-unit text lines (hairlines at 48 px, gone at 16 px), and no theming template (it stayed blue when the wallpaper colours changed).

**Decision:** **FI1**, a folder: the body in ink (a 96 × 68 rounded block, radius 16), the tab as an accent pill (50 × 24) above it with a gap. Packaged as `files/nix/spectra-files.svg` (installed to hicolor `scalable/apps`, the desktop entry's `Icon=spectra-files`); theming gets the `spectra-files` template in its `icons` target.

**Also the name** (you, 2026-12-04: "its only called files, the rest apps are called spectra *"): "Spectra Files" like Spectra Music and Spectra Calendar: the desktop entry's name, the window title (the picker keeps the request's title or "Choose files") and the notifications' app name; the docs site keeps the short "Files" like "Music".

Not picked (kept in the mockup only): FI2 folder with yazi's three columns cut out, FI3 three column pills with a mauve cursor row (the agent's recommendation), FI4 a folder silhouette with a mauve cursor row.

**Flaws:** FI1's silhouette is close to Calendar's (a bar over a block); the short tab is what tells them apart, more so at 16 px. Nothing says "yazi-like" in it.
**Open:** your live look (launcher, dock, notifications); the themed icon needs a theming release before it reaches you; hand-tuned 16/24 px files (as for 139).
