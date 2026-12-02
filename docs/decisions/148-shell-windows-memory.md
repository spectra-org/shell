# 148 Shell memory: fewer mapped windows, cheaper GPU contexts
Status: done (phases 1 and 2, merged 2026-12-02; phase 3 open) · Source: you ("plan 3", hot spot 3 of 146; 2026-12-02: "sounds like a smart thing to do, get started"; the no-fade rule in the Hyprland file Spectra generates; Vulkan opt-in first, default after your live test); inventory, numbers and plan inferred

**Decision:** cut the shell's cost per mapped layer window first (cheap, env only), then the number of windows mapped at idle (unmap what shows nothing), and only then, if still over 146's budget (shell ≤ 500 MiB, ≤ 1 % CPU), merge the per-monitor overlays into one window per screen. Each phase is measured with `tools/perf/measure` (live, 10 min idle) and the GPU headless run below, before and after.

**Inventory (live, 2026-12-01, 3 monitors; `hyprctl layers` read-only + `/proc/<qs>/task/*/comm`):** 33 mapped layer windows = 33 `QSGRenderThread`s, 11 per monitor:

| Namespace (file) | Per screen | Mapped at idle | Why mapped / purpose |
|---|---|---|---|
| spectra-wallpaper (Background) | 1 | yes | wallpaper, Background layer |
| spectra-bar (Bar) | 1 | yes | the bar, reserves its zone |
| spectra-bar-popout (BarPopout) | 1 | yes, empty | follows the bar's `visible`; hover popouts |
| spectra-screen-corner (ScreenCorner) | 2 | yes | bar corners "all": the two far corners, no input |
| spectra-dock + spectra-dock-zone (WidgetDock) | 2 | yes, also on screens with nothing docked | `Dock.configured(edge)` is global; "always mapped" for the slide; 1 px zone window reserves space |
| spectra-stats (StatsPanel) | 1 | yes, empty | `visible: true` so Hyprland's layer fade never plays over the slide; game mode only |
| spectra-notifications (HistoryPanel, place "drawer") | 1 | yes, empty | same fade reason; opened by spectra:history |
| spectra-osd (OsdPanel) | 1 | yes, empty | same fade reason |
| spectra-osd-hover (OsdHoverStrip) | 1 | yes | edge hover input strip (`[osd] hover`) |

Created but unmapped at idle (no render thread, see below): PopupStack (while popups), LauncherPanel, HistoryPanel "float", SharingTab/SharingFrame, GameStrip, MediaWidget/WeatherWidget/CalendarWidget (docked here), DesktopWidget windows. LazyLoader-only: LockPreview, AreaPicker, Home panel/drawer/window/widget, Music float/drawer/dock/widget, WidgetDock per edge, vault's prompt, share picker windows. So 16 of 33 mapped windows draw nothing at idle (bar-popout, stats, history, osd ×3, plus 2 dock + 2 dock-zone on the two screens without docked widgets).

**Cost per mapped window (measured):** each has a render thread and its own GL context; radeonsi (RX 9070) adds 2 `gl` (glthread), 2 `gdrv` (gallium threaded context) and 2 `traceq` threads per window: 7 threads each (33 × 7 + 26 = 257 threads live). A hidden window (`visible: false`) frees its render thread and context: a probe with two hidden windows had 12 threads. Live qs: 759 MiB RSS, 613 MiB PSS (588 anonymous, of it 60 MiB QML JS heap); 35 equal 6.5 MiB and 36 equal 1 MiB anonymous maps track the window count (per-context driver state).

**Experiment (headless sway, GLES renderer on the GPU's render node, 3 × 2560×1440, this tree's shell, sandbox config + a docked media widget: 27 mapped windows; one sample each, 25 s after start; scratch script, not committed):**

| Variant | RSS MiB | PSS MiB | Threads | Render threads |
|---|---|---|---|---|
| default (threaded, GL) | 413–420 | 331–338 | 205–209 | 27 |
| `QSG_RENDER_LOOP=basic` | 372–373 | 290–306 | 178 | 0 |
| `mesa_glthread=false` | 404–406 | 307–323 | 151 | 27 |
| `MALLOC_ARENA_MAX=2` | 413 | 306 | 205 | 27 |
| basic + no glthread + arena 2 | 366 | 283 | 125 | 0 |
| `QSG_RHI_BACKEND=vulkan` | 311–312 | 248–249 | 46–47 | 27 |
| `QT_QUICK_BACKEND=software` | 254 | 185 | 11 | 0 |

So a mapped GL window costs ≈ 6 MiB RSS and 7 threads here (live windows are larger and older, likely more); under Vulkan ≈ 2 MiB and 1 thread. Show latency (probe: a 600×400 window, 300 items, trigger → first `frameSwapped`, median of 10): hidden → visible 11 ms, LazyLoader create → first frame 13 ms (basic loop: 9 and 10 ms). Remapping costs one context creation either way; LazyLoader adds ~2 ms of QML instantiation and saves only the items' memory.

**Options (savings for the live 33 windows, estimated from the per-window cost above):**
- **(a) Unmap what draws nothing at idle** (stats, history drawer, osd, bar-popout ×3 each; dock + zone only on screens where a widget docks): 16 windows, ≈ 100 MiB and ≈ 110 threads (GL). Show latency +~11 ms (a frame). The reason they stay mapped is Hyprland's layer fade on map/unmap playing over the slides: fix with a layer rule without animation for those namespaces (`noanim`; a line in your hyprland.lua, or the daemon sets it via `crates/hyprland` at start), then map at slide start and unmap at slide end. LazyLoader on top only for big content (launcher, history): little extra. Work: small (5 files, one rule). Risk: low; a first frame drawn before the slide's first position (probe it).
- **(b) One "drawers" window per screen, like Caelestia** (`modules/drawers/ContentWindow.qml`: one fullscreen Top-layer window, `ExclusionMode.Ignore`, holding bar, border, popouts, launcher, dashboard, session, sidebar, OSD, notifications, utilities; its `mask` is a `Regions` Region = the frame XOR'd with the screen, minus each panel's current rect (`Intersection.Subtract`, sized by each panel's slide progress); four 1×1 empty-mask windows (`Exclusions.qml`) reserve the edges; the window moves to Overlay over fullscreen; one HyprlandFocusGrab; keyboard OnDemand while launcher/session is open): 11 → ~4 per screen (wallpaper, content, bar zone, dock zone), ≈ 21 windows, ≈ 130 MiB, ≈ 150 threads. Flaws: Qt Quick repaints and Qt Wayland damages the whole surface, so any animation (OSD, clock, workspace dot) redraws a 2560×1440 buffer (GPU fill, compositor damage, more idle GPU/CPU; 146 doesn't measure GPU); one layer for all pieces (OSD/notifications are Overlay today, bar Top); Hyprland rules (blur, ignorealpha) per namespace no longer per piece; one keyboard-focus mode; masks must track every slide; a fullscreen transparent buffer per screen (~14 MiB VRAM ×3 buffers). Work: large (bar, popout, OSD, hover strip, stats, history, dock, corners into one content tree). Risk: high (input regions, multi-monitor, game mode, fullscreen).
- **(c) `QSG_RENDER_LOOP=basic`:** measured −45 MiB RSS, −27 threads (contexts stay: one per window). All windows render on the GUI thread, one after another: a JS stall (daemon state parse, launcher search, model rebuilds) freezes every animation on every monitor, and the monitors' frames are serialized (fine at 60 Hz, a risk at mixed refresh rates). Caelestia pins `threaded` explicitly. Work: one pragma. Risk: medium; your eyes decide.
- **(d) Mesa env:** `mesa_glthread=false` −54 threads, −10 to −15 MiB RSS; glthread only helps CPU-bound GL submitters, not small Quick scenes; safe. `MALLOC_ARENA_MAX=2`: no clear effect in 25 s (PSS −30 once, RSS −5); may matter on a days-old process (per-thread arenas fragment): measure live. `GALLIUM_THREAD=0` (drops `gdrv`) and the `traceq` queue: not measured, debug knobs, not proposed.
- **(e) Vulkan RHI (`QSG_RHI_BACKEND=vulkan`):** measured −105 MiB RSS, −85 PSS, −160 threads (no Mesa GL threads; radv shares its device setup), the bar rendered identically (grim on the headless output). Shaders are fine (the kit's `.qsb` carry SPIR-V). Flaws: Quickshell's ScreencopyView (LockShot, AreaPicker, share picker thumbs) and the wallpaper/lock paths are untested under Vulkan; NVIDIA and old GPUs differ; a driver hang hits a less used path. Work: one env/pragma plus live tests of lock, capture, share picker. Risk: medium.
- **(f) Software backend:** measured 254 MiB, 11 threads, but no shader effects (Surface shadows, TintIcon, MediaBleed, lock blur) and CPU rasterization of every animation (against the CPU budget). Rejected.
- **(g) Smaller things:** screen corners (6 windows, ≈ 36 MiB) could live in the dock/stats windows or go with (b); the OSD hover strip could be part of the OSD window's mask once (a) unmaps the OSD (it must stay mapped for hover, so merge the other way: the strip window grows into the OSD when shown).

**Recommendation (phases, each measured against 146):**
1. **Env only (hours):** `mesa_glthread=false` as a `//@ pragma Env` in `shell/shell.qml`; try `QSG_RHI_BACKEND=vulkan` behind the same pragma on a branch, live-test lock, capture, share picker, wallpaper, theme switch; keep it if clean. Expected live: ≈ 750 → ≈ 600 MiB, 257 → ~60 threads with Vulkan; ≈ 735 MiB, ~200 threads without.
2. **Unmap idle windows (a day):** dock windows only on screens with docked widgets; stats, history drawer, OSD, bar popout mapped from slide start to slide end, with a no-fade layer rule. Expected ≈ −100 MiB (GL) / −35 MiB (Vulkan), −16 render threads. Budget reached after 1+2 is likely (≈ 500 MiB with Vulkan).
3. **Only if still over budget:** `QSG_RENDER_LOOP=basic` as an option (off by default), or (b) the per-screen drawers window as its own decision with mockup-free behaviour parity checks.
Measure: `tools/perf/measure` live (RSS, PSS, threads, CPU, 10 min idle) before/after each phase, plus the headless GPU run (sway GLES on the render node, 3 outputs) as the repeatable number; worth folding into `tools/perf/baseline --shell --gpu`.

**Built (phases 1 and 2, 2026-12-02):**
- Phase 1: `spectra shell` starts qs (only qs) with `mesa_glthread=false`, and with `[shell] renderer = "vulkan"` (default `"gl"`, read at every qs start) `QSG_RHI_BACKEND=vulkan`; a value already in the environment wins. `SPECTRA_SHELL_ENV` names what was added; `SessionEnv.restore` unsets those for the apps the shell starts (games keep Mesa's GL thread). In `spectra shell` rather than a `//@ pragma Env`: the renderer is a config key.
- Phase 2: BarPopout, HistoryPanel (drawer), OsdPanel and StatsPanel are `visible` from the slide in's start to the slide out's end (`wanted || progress > 0`); WidgetDock and its zone window only while `Dock.column(screen, edge)` is not empty (or sliding out). `programs.spectra.hyprland`'s recommended layer rules add `no_anim` for spectra-bar-popout, -notifications, -osd, -stats, -dock, -dock-zone (your own Hyprland rules don't load the generated file: add them there). The music/home drawers stay always mapped (only while their place is "drawer"; not in the inventory's idle set).
- `tools/window-map-test/run.sh [--gpu]`: each window opens and closes three times on a headless sway: unmapped while closed, mapped at the open, the slide drawn (9–13 frames each way), unmapped only after the slide out, its render thread gone (fails on master's QML). `tools/perf/baseline --shell --gpu [--renderer gl|vulkan|plain] [--shell-dir] [--config]`.
- Numbers (headless sway, GLES on the RX 9070's render node, 3 × 2560×1440, sandbox config + a docked media widget + `[osd] hover`; qs, 2–4 runs each, 25 s after start; RSS jitters ±25 MiB between runs under GL):

| | RSS MiB | PSS MiB | Threads | Render threads |
|---|---|---|---|---|
| before (master) | 392–430 | 324–348 | 206–212 | 27 |
| phase 1, GL | 380–419 | 313–337 | 152–156 | 27 |
| phase 1, Vulkan | 317–319 | 238–261 | 47–48 | 27 |
| phases 1+2, GL | 329–332 | 239–261 | 73–80 | 11 |
| phases 1+2, Vulkan | 270–272 | 213–226 | 31–32 | 11 |

  Live before (2026-12-02, 48 min up): 735 MiB RSS, 599 MiB PSS, 260 threads, 33 render threads. Scaled by the headless ratios: ≈ 580 MiB with GL, ≈ 480 MiB with Vulkan; 33 → 17 windows. So 146's 500 MiB is likely reached only with Vulkan: measure live (`tools/perf/measure`).
- Show latency (window-map-test --gpu, trigger → first frame swapped, 15 opens): before (always mapped) 2–6 ms; now median 35 ms (10–65 ms; the dock, which also builds its widget, ~110 ms) with GL, median 46 ms with Vulkan. Over the ~20 ms budget: mapping costs a context and a configure round trip; the first frame shows the slide at 10–20 %, not at 0. Your eyes decide; if the OSD (volume keys) feels late, keep only the OSD mapped (3 windows, ≈ 15 MiB).

**Why:** the window count, not the QML, is the cost: nine in ten of the shell's threads and ≈ 200 MiB are per-window GPU contexts, and almost half the mapped windows draw nothing at idle.
**Flaws:** one sample per variant, 25 s after start (no long-uptime growth, no real wallpapers, tray, history); the headless run has 27 windows and no Hyprland, so per-window cost is extrapolated to the live 33; the live per-window cost may be higher (taller windows, older heaps). No GPU memory or GPU time measured (VRAM per swapchain not in RSS). The no-fade layer rule touches your Hyprland config (or the daemon sets it at runtime: Spectra then writes compositor rules). Vulkan untested on your session and on other GPUs.
**Flaws (built):** the show latency is over budget (above); radv prints "not a conformant Vulkan implementation" for the RX 9070 (RDNA4) in this Mesa; the window-map probe is not a flake check (it needs tools/sandbox and a GPU for the thread checks).
**Open:** your live test (each window opens and closes with its slide, no Hyprland fade with the rules; lock, area picker and share picker under Vulkan); Vulkan as the default after it; live numbers with `tools/perf/measure`; phase 3 and (b) only if still over budget.
