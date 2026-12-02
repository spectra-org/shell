# 058 One command starts daemon and shell
Status: done · Source: you + inferred

**Decision:** `spectra shell` starts the daemon and the shell together, like `caelestia shell` (you: "daemon and shell should be started together with one command/binary like caelestia").

- **One process:** the daemon runs inside `spectra shell` (the same code as `spectra daemon`); the shell (`qs -p <shell dir>/shell.qml`) is its child. Both log to the same output (shell lines prefixed). Ctrl+C, SIGTERM or SIGHUP stops the shell, then the daemon.
- **Shell crash (inferred):** restarted after 1 s; after 5 crashes within 60 s it gives up and exits with an error (the daemon too).
- **`-d`:** detaches (new session, output to `$XDG_STATE_HOME/spectra/shell.log`), for Hyprland's startup line, like `caelestia shell -d`. A second `spectra shell` while one runs exits with an error (the daemon socket is taken).
- **Finding things:** `qs`: `--qs`, else `SPECTRA_QS`, else the package's pinned quickshell (set by the package wrapper), else `qs` on PATH. Shell dir: `--shell-dir`, else `SPECTRA_SHELL_DIR`, else `<exe>/../share/spectra/shell` (the package), else `./shell` (the repo).
- **Environment:** the shell gets the daemon's environment; in the repo, run it outside `nix develop` (as CLAUDE.md already says for qs) so launched apps don't inherit the dev shell.
- **Dev (you: "make it work correctly for dev too"):** `tools/dev [args]` builds with `nix develop -c cargo build` (which also links the fonts), takes the pinned `qs` path from the dev shell, and runs `./target/debug/spectra shell --qs <that> --shell-dir <repo>/shell [args]` in the caller's own environment, so no `env (nix develop …)` line is needed and launched apps don't inherit the dev shell. QML still hot-reloads from the repo.
- `spectra daemon` stays (daemon alone). The home-manager module (031) runs one user service, `spectra shell`, instead of two.

**Hard kills:** the shell child gets the parent-death signal (SIGTERM), so it also goes when `spectra shell` is killed with SIGKILL or crashes (checked).

**Flaws:**
- **One process for both:** a daemon crash also takes the shell down (it restarts with the service).
- **The dev run** needs the built binary outside the dev shell, or the dev shell's environment leaks into launched apps.

**Open:**
- none.

**Built (2026-11-20):** `crates/spectra/src/shell.rs` (resolution order, crash window, supervisor, detach via setsid with rustix; unit-tested), `Cmd::Shell` in main.rs (the daemon takes its shutdown future; `spectra daemon` unchanged), `tools/dev`, package wrapper `--set-default SPECTRA_QS`, one hm service `spectra` (`--qs ${cfg.quickshell}/bin/qs`, KillMode=process kept for recordings), flake check updated. Real runs: tools/dev and `-d` both stopped cleanly on SIGTERM (qs child gone, socket removed), second instance refused with a clear message.
