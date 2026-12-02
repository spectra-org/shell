# 001 Platform: Hyprland + Quickshell (+ Rust daemon)
Status: done · Source: you (repo setup)

**Decision:** UI in Quickshell (QML), logic in a Rust daemon (007), on Hyprland (016).
**Why:** Same stack Caelestia uses. Fully scriptable and declaratively packaged.

**Flaws:**
- NixOS is how *you* run it, not a requirement. See 016 portability.
- Quickshell is pre-1.0, so APIs change between releases. Pin the version.
- `Quickshell.Hyprland` locks you to Hyprland. Contained per 016.

**Open:** none. Hyprland now, contained per 016. NixOS optional per 018.
