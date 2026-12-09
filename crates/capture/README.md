# spectra-capture

Screenshots, screen recording and game clips for the daemon. The shell's area picker takes the shot; this crate does what follows (clipboard, file, editor, notification), runs the recorder and keeps the clips replay buffer during a game session.

## How it works now
- Screenshots: the shell's area picker (`shell/modules/capture/`, `designs/minimal/AreaPicker.qml`) saves the pick into `$XDG_RUNTIME_DIR/spectra/shots` (emptied and made 0700 at start) and tells the daemon the plain file name; whole-monitor grabs (`screenshot_monitor`, the game panel's button) the daemon takes itself. Then `[screenshot] after` in order: `clipboard` (default), `file` (into `dir`, default `~/Pictures/Screenshots`), `editor` (swappy); without `editor` a notification offers Edit and Save.
- A shot announces itself with `OwnCapture` first, so it never counts as a screen share.
- Recording (`record.rs`): one task owns the state Idle -> Picking (slurp) -> Active -> Stopping. `spectra record [--region] [--sound] [--clipboard]` starts/stops, `--pause` alone pauses. State file `$XDG_RUNTIME_DIR/spectra/recording.json`, so a restarted daemon resumes a running recording. `[record] dir` default `~/Videos/Recordings`, `extra_args` go after `-v no`.
- Recorder port `Recorder` (`recorder.rs`), one adapter: gpu-screen-recorder (`adapters/`, the only place that knows its argv); `[record] recorder` must name a known one.
- Clips (`clips/`): with `[gaming.clips] enable = true` (off by default) a replay buffer of the game's monitor while a game session lives; `clip_save` (global `spectra:clip`, the panel's button) writes the last `length_s` (default 30, 5-300) into `dir` (default `~/Videos/Clips`). Restarted when the game moves monitors; a dead recorder stays dead until the next session (`state.clips` shows the error).
- External tools run behind the `Tools` port (argv, never a shell), so tests never start one. The recording notification's Watch and Open run xdg-open as an app (`Tools::spawn_app`: its own systemd scope, 169), so a daemon restart leaves the player or file manager running; swappy and the rest are helpers in the daemon's cgroup. In the package they ship on the wrapper PATH (grim, slurp, swappy, wl-clipboard, libnotify, gpu-screen-recorder, xdg-utils, coreutils).
- Each part turns itself off without `XDG_RUNTIME_DIR`. No password for recording needs `programs.gpu-screen-recorder.enable` (NixOS: `programs.spectra.recording.enable`).
- History: decisions 044 (screenshot and recording, Caelestia's tools), 092 (clips) (docs/decisions/).

## Files
- `src/config.rs`: `[screenshot]`, `[record]`
- `src/screenshot.rs`: picks, monitor grabs, after steps
- `src/record.rs`, `src/record/`: the recording state, start, files, notifications
- `src/recorder.rs`: the recorder port; `src/adapters/gpu_screen_recorder.rs`: its adapter
- `src/clips/`: the game clips replay buffer
- `src/tools.rs`: the external program port; `src/names.rs`: file names and stamps
- `src/feature.rs`: the daemon feature; `src/tests.rs`: the behaviour tests
- `shell/modules/capture/`, `shell/designs/minimal/AreaPicker.qml`; CLI `crates/spectra/src/cli/capture.rs`
