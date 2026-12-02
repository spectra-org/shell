# 030 Hide shell UI from screen shares
Status: proposed · Source: you ("having that not be visible on screenshare be possible")

**Decision (proposed):** The project must be *able* to keep its own UI (indicators, popups, private panels) out of what others see in a share. Designs decide what to hide.

**How, in layers:**
1. **Window shares:** free. A window capture contains only that window, never shell panels.
2. **Monitor shares, any compositor:** the daemon already knows which monitors are shared (`sharing.monitors`). A design can simply not draw private UI there.
3. **Monitor shares, Hyprland:** Hyprland 0.56 has a `no_screen_share` rule (found in the binary). If it works on layer surfaces, a panel stays visible to you but is invisible in the stream. Needs the shell to set a layer namespace (e.g. `spectra-private`), plus a rule in the Hyprland config (the user's configuration / home-manager module, 018), never in shell code (016).

**Flaws:**
- **Unverified:** `no_screen_share` sits next to the *window* rule effects. Whether it applies to layer (shell) surfaces needs a 2-minute test.
- Layer 2 hides the UI from *you* too on that monitor. Fine for an indicator, bad for anything you need to see while presenting.
- Hiding is a privacy feature. If it silently fails, private UI leaks into the stream. Prefer layer 2 (deterministic) for anything truly private (010), and layer 3 as a convenience.

**Open:** test layer 3 on your setup, then decide which UI gets which layer.
