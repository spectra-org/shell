# capture: notes for agents
Read the root AGENTS.md first; this file adds the rules for capture. Tier: stable.

## Rules
- A feature crate: depends on `spectra-core` only among Spectra crates (plus `serde`, `serde_json`, `anyhow`, `rustix`, `percent-encoding`); never on another feature crate. Hyprland's monitors come in as a function (`MonitorsFn`) from the daemon's feature list.
- Never run grim, slurp, swappy, wl-copy, notify-send, gpu-screen-recorder or xdg-open for real; tests use the fake `Tools` and `Recorder`.
- External programs only through `Tools` (argv, never a shell); recorder argv only in its adapter.
- Every own screen copy announces `OwnCapture` before it starts, or it shows as a screen share.
- Live checks set `[screenshot] enable = false` and `[record] enable = false`.
- A config type change: derive `schemars::JsonSchema`, then `tools/nix-options/gen` and commit both.

## Gotchas
- Tools run in spawned tasks; an event loop never awaits one. Notifications and their buttons outlive the recording state.
- `after` takes one value or a list; `~/` in `dir` is expanded, and a `~` left over (HOME unset) is a config error.
- The shots dir is emptied at every daemon start.
- `recording.json` lets a restarted daemon (tools/dev --watch) pick up a running recording.
- Recording without a password needs the NixOS side (`programs.gpu-screen-recorder.enable`); give the user the line.
- Hyprland: the area picker wants `hl.layer_rule` no_anim on `spectra-area-picker` (docs/running.md).

## Live test
1. `nix develop -c cargo test -p spectra-capture`.
2. Daemon on a temp `SPECTRA_SOCKET`/`SPECTRA_CONFIG`/`XDG_STATE_HOME` with `[screenshot] enable = false`, `[record] enable = false`: `spectra status` shows capture off; `spectra record` answers without starting anything.
3. Gallery for the game panel's Clips card: `nix develop -c tools/gallery/render.sh <out> all Stats`.
Details: docs/running.md (screenshot/record, game overlay).
