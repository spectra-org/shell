# 044 Screenshot and recording: Caelestia's tools
Status: done · Source: you + inferred

**Decision (you: "basically already kinda perfect, maybe we can just have their version"):** Take over Caelestia's area picker and its `record` command, with their behaviour. No new design work now. You may tweak it later.

**Screenshot (same as Caelestia):**
- `spectra:screenshot`: the area picker on every monitor. It snaps to the window under the cursor, a click takes that window, a drag takes a region, Esc cancels.
- `spectra:screenshot_freeze`: the same, with the screen frozen when it opens.
- `spectra:screenshot_monitor`: the focused monitor at once, no picker. Copied to the clipboard, with a notification offering Edit and Save.
- You: "all that makes sense, but currently all that I use in Caelestia". So no separate "focused window" action; the picker's click covers it.

**After a pick (you: "clipboard by default", "have it do both, configurable"):** `[screenshot] after = "clipboard"` (default) | `"editor"` (swappy) | `"file"`, or any list: `after = ["clipboard", "editor"]`. Without `"editor"`, a notification offers Edit and Save (inferred, like Caelestia's monitor capture). `dir` defaults to `~/Pictures/Screenshots`.

**Recording (same as Caelestia):**
- `spectra record` starts or stops gpu-screen-recorder on the focused monitor. `--region` picks a region with slurp. `--sound` adds the default output.
- `--pause` pauses or resumes. `--clipboard` copies the file on stop.
- A notification on start. On stop: Watch, Open, Delete.
- `[record] dir` defaults to `~/Videos/Recordings`. `extra_args` is passed to the recorder.
- **Swappable recorder (you: "domain driven"):** `crates/capture` has one interface for start, stop and pause, and gpu-screen-recorder is an adapter in its own file. `[record] recorder = "gpu-screen-recorder"`. A new recorder is one adapter file plus its name in config.
- **No password (you):** you add `programs.gpu-screen-recorder.enable = true;` to your NixOS config, the one system change here (you accepted it for this).

**Your binds (you change them):**
```lua
hl.bind("SUPER + SHIFT + S", (hl.dsp.global("spectra:screenshot")))
hl.bind("CTRL + SUPER + R", (hl.dsp.exec_cmd("spectra record")))
hl.bind("ALT + SUPER + R", (hl.dsp.exec_cmd("spectra record --region")))
```

**How (inferred):**
- The picker is a port of `modules/areapicker` (GPL-3.0, same as this repo, 014) into `shell/`: window data in `modules/`, visuals in the design.
- The recorder lives in a daemon module `crates/capture`, because a recording must survive a shell restart and `spectra record` needs one owner.
- grim, slurp, swappy, wl-clipboard, libnotify and gpu-screen-recorder ship with spectra (041: nothing installed on the system).

**Differences from Caelestia, all forced or safer:**
- Caelestia saves picks through its own C++ plugin (`CUtils.saveItem`), which spectra doesn't have. The plan picks Qt's `grabToImage` or `grim -g`, and must keep native resolution.
- Caelestia writes picks to `/tmp` with default permissions. spectra uses a private directory in `$XDG_RUNTIME_DIR/spectra`.
- Caelestia stops the recorder with `pkill -f gpu-screen-recorder`, which hits any recorder on the system. The daemon stops only the process it started.

**Flaws:**
- **Recording needs one system line for no password.** A package can't hold the capability `gsr-kms-server` needs. Without `programs.gpu-screen-recorder.enable = true;` in your NixOS config, recording still works but asks for your password. A home-manager-only install can't avoid that.
- **Nothing reacts to sharing (you: "don't care right now").** The picker, swappy and the notification can all appear in a monitor share.
- **A real share can be missed for a moment.** A monitor share that starts on the same monitor within 2 s of a screenshot counts as spectra' own copy, until it restarts. If the daemon doesn't answer the picker within 500 ms, the picker's copy counts as a share (the safe side).
- **The picker animates until you add a Hyprland rule.** Your config has `no_anim` for `caelestia-area-picker`. The new namespace `spectra-area-picker` needs its own rule in your configuration.
- **A recording survives a daemon restart** (the service uses `KillMode = "process"`), and is recovered if the recorder dies. A logout mid-recording can leave a hidden `.recording-*.mp4` in `[record] dir`.
- **A `save_dir` in your own swappy config wins** over `[screenshot] dir`.
- **A notification history entry can lose its thumbnail:** the image hint points at the temp file, which is removed once the notification closes.
- **Picks need the daemon:** without it the picker does not open.
- **A selection stays on one monitor,** like Caelestia.
- **No recording indicator,** same as Caelestia: only the start notification tells you it's running, and a popup can be missed.
- **Region recording uses slurp, the picker doesn't,** so the two region pickers look different. Caelestia has the same split.
- **The picker's colours are fixed copies** of Caelestia's catppuccin macchiato values (`#bac3ff` border, `#42455c` at 30 % outside the selection). They don't follow a scheme change. The animation values come from Caelestia's older QML; its current build compiles them in, so a later Caelestia change wouldn't show here.
- **The install grows** by eight bundled tools (grim, slurp, swappy, wl-clipboard, libnotify, gpu-screen-recorder, xdg-utils, coreutils).

**Rulings (plan):**
- The daemon does the after-capture steps, not the shell; the bundled tools are on the daemon's PATH.
- The shell sends a file name, never a path: `screenshot_taken` with a plain `*.png` name in the daemon's temp directory (`$XDG_RUNTIME_DIR/spectra/shots`).
- The shell saves picks with `ShaderEffectSource` and `grabToImage`, scaled by the window's `devicePixelRatio` to keep native resolution.
- `spectra:screenshot_monitor` uses the same `after` list as picks. Default: clipboard plus a notification.
- The picker does not open while locked, or a second time while open.
- Recorder and monitor capture ask Hyprland for fresh monitor data when pressed.
- The recording's temp file is `.recording-<stamp>.mp4` in `[record] dir` (same filesystem for the rename). `$XDG_RUNTIME_DIR/spectra/recording.json` holds pid, temp file and clipboard flag; at daemon start a live recorder is adopted, a dead one is recovered with a "Recording recovered" notification.
- Open on a finished recording uses `xdg-open <dir>`; it costs Caelestia's file highlight.
- swappy's Save goes to `[screenshot] dir` (superseded at acceptance, see below).
- A selection smaller than 1 px cancels.

**Rulings (build):**
- The service sets `KillMode = "process"` on `spectra-daemon` only, so a recording survives a daemon restart.
- File names use the recording's start time (Caelestia uses stop time).
- Failures with no exit status use own wording: `<recorder> could not start. See the daemon log.`, `No focused monitor. See the daemon log.`
- Recovery after a dead recorder does not copy to the clipboard; adopting a live one does.
- In freeze mode the picker's window list stops following 250 ms after open, so refreshed Hyprland data has arrived.
- The recorder runs with `-v no` before `extra_args`, as its per-second FPS line would flood the daemon log. It refuses a repeated option, so `-v` in `extra_args` makes the recording fail.
- A `Screenshot failed` notification, body ending `See the daemon log.`, covers a failed grab, a failed Save, and a shot where neither the clipboard nor the file step worked (that one still offers Edit and Save).
- The picker has a 3 s watchdog from release: if the pick doesn't finish, it warns and closes. In freeze mode a release before the first frame is ignored.

**Rulings (acceptance, you: "thats stupid", "more exactly like caelestia"):**
- **spectra' own screen copies are not shares.** Before the picker copies a screen, the shell sends `own_capture` with the monitor names and waits for the daemon's `own_capture_ok`. For 2 s, a monitor or region screencast starting on those monitors, and its matching stop, is ignored by sharing: no sharing mode, hold or safe wallpaper. The daemon's monitor grab does the same for its monitor. Window screencasts never count as own.
- **swappy runs in your own environment,** like Caelestia, so it has your GTK theme. Only `XDG_DESKTOP_DIR` (swappy's default Save folder) is set to `[screenshot] dir`. No generated config.
- **The picker uses Caelestia's colours and animations:** border `#bac3ff`, outside `#42455c` at 0.3; selection moves in 500 ms with Caelestia's expressive overshoot curve, fades in 600 ms.
- The daemon reads Hyprland 0.57's monitor data, where a closed special workspace has no `id`.
- **The picker reads monitors, windows and the cursor from `hyprctl`** (`-j monitors`, `-j clients`, `-j cursorpos`) at every open, not from Quickshell: its window data never told the picker it had arrived, so snapping found no windows. (Quickshell's monitor data is fine on Hyprland 0.57; an early check that seemed to show otherwise had called `refreshMonitors()` while Quickshell was still starting, which leaves the monitors empty.) Only numbers and workspace names are kept. Like Caelestia, the selection starts on the window under the cursor.
- **Only the picker on the cursor's screen takes exclusive keyboard focus** (all of them until the cursor is known), as with one exclusive layer per screen only the rightmost screen got pointer input. The cursor is polled with `hyprctl -j cursorpos` every 50 ms while the picker is open; the screen stays put while pressed or saving.
- **One selection across all screens** (you: "only see the one that im actually focussed on", and no jump between monitors): the selection is kept in global coordinates and every screen draws its part, so a move to another screen's window slides across the edge like a move on one screen. It starts as the whole desktop and shrinks onto the window under the cursor (Caelestia starts from the full screen). A drag stays on its screen.
- **The recorder gets a `SHELL` listed in /etc/shells** (`/bin/sh` first) when the daemon's isn't, as pkexec refuses an unlisted one (the Nix dev shell's bash).

**Open:**
- none. You accepted it on 2026-11-18 after testing the picker (all monitors), freeze, the monitor shot, swappy and a plain recording. Not tried by you: the `after` lists, region, sound, pause and clipboard recording, a daemon restart mid-recording, and whether recording counts as a share.

**Later (you: "tweak it a bit at some point"):**
- Your own ideas for the picker.
- A recording indicator on the bar.
- Hiding the picker from shares (030).
