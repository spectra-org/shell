# 016 Portability
Status: accepted · Source: you

**Decision:**
- **Compositor:** Hyprland only for now. Niri or another compositor *maybe*, far future.
- **Distro:** not tied to NixOS. Packaging → 018.
- **Insurance (cheap):** all compositor-specific code lives in *one* place per language: one QML service, one Rust module. Nothing else talks to Hyprland directly.

**Why:** A full compositor abstraction now costs a lot for a "maybe". Keeping the code in one place costs almost nothing, and a later port means rewriting that one file, not hunting through the whole shell.

**Flaws:**
- Quickshell's `Quickshell.Hyprland` is very handy to use everywhere. The rule needs discipline: wrap it, never import it in UI files.
- Niri and Hyprland don't share the same concepts (scrolling columns vs workspaces). The wrapper can't hide that, so a port will still touch UI that shows workspaces.
- **Hardware:** no AMD-only paths. The old spec read AMD GPU sysfs directly. Unsupported hardware must show `--`, never crash.

**Spike finding:** Quickshell 0.3.2 has a compositor-agnostic `Quickshell.WindowManager` (`Windowset` = workspace: `name`, `active`, `urgent`, `activate()`). Use it for workspace UI instead of `Quickshell.Hyprland` where it's enough. That shrinks a future Niri port further.
