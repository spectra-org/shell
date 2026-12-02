# 019 Theming
Status: done · Source: you

**Decision:** Each design (021) gets its colors from a swappable **theme**, never hardcoded. Theme sources:
- **Presets** (pick a theme): required
- **Wallpaper-derived:** must be *possible*. Whether you use it is decided later.

**How:** Design UI uses only *roles* (`hero`, `support`, `accent2`, `alert`, `bg`...), never color values. A theme maps roles → colors. Wallpaper-derived is just another theme source.

**Flaws:**
- A wallpaper-derived palette can produce bad contrast or a muddy hero color. Needs a check that clamps or rejects bad results.
- The `alert` color should stay recognizable across a design's themes (011).
- Wallpaper → palette generation: shell (QML) or daemon (Rust)? Rust is likely better (image processing, caching).
