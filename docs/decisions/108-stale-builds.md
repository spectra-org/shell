# 108 Updates take effect: stale services and app windows are replaced
Status: done (merged 2026-11-23) · Source: you (2026-11-23: after `home-manager switch` the music app showed the old empty screen; fix it so updates take effect without a manual quit or restart) + inferred (marked)

**The bug:** the running `spectra-music serve` was the old store build (started before the switch), and the visible music app was a hidden `qs -p <checkout>/apps/music/shell/music-app.qml` from an earlier `tools/dev` session (`close = "hide"` keeps it); the installed launcher reused it because the app is "one instance" (by ShellId, whatever its path). The daemon compared builds only with `player_handover = "build"` (and wrongly: the wrapper script against the wrapped binary).

**Decision:**
- **Which build (kit crate `crates/build`, `spectra-build`, std only):** a service's `hello` carries `exe` (its real executable, `/proc/self/exe`) beside `build` (inode and change time). A client resolves the binary it would start (`SPECTRA_<APP>`, beside it, PATH) through Nix wrappers (`bin/x` → `bin/.x-wrapped`) and compares: **another install** (another path: a new store path, the dev checkout against the package), **rebuilt** (same path, new file), or unknown (never acted on). A service from before 108 (no `exe`) with another id counts as another install, once.
- **Daemon-spawned services:** the daemon's clients replace another install always; music by its hand-over (`serve --take-over`, playback goes on), calendar and home by `quit` then a start from the daemon's binary (held calendar deletes go out first). A rebuild: music only with `player_handover = "build"` (as before, inferred: tools/dev rebuilds should not hand over each time), calendar and home always (inferred: cheap). At most once per mismatch (`Once`): a replacement that is still another build (a unit pointing at another package) is logged and left, never a loop.
- **systemd units (107):** the unit files name the store path, so home-manager's sd-switch restarts a running calendar or home unit whose package changed. The music unit has `X-SwitchMethod=reload`, `ExecReload=spectra-music handover` (a new `serve --take-over` started here, inside the unit) and `NotifyAccess=all`: the new service sends `MAINPID=<own pid>` before the old one goes, so the unit stays up and **playback goes on** (107's flaw "resumes paused" is gone). `ExecStart` is `serve --take-over` (a service running outside the unit hands over to it). `spectra-music restart` and the daemon's take-over under systemd are `systemctl reload-or-restart`.
- **App windows (music, calendar):** an instance started from another entry (another store path, the dev checkout) is another build. Callers never ask it: `<app> app open|toggle` (qsapp) and the shell's `spectra:music` / `qs ipc call music|calendar …` (AppLink) start the app from their own entry; the new app's `claim()` (`qs list -a -j`, same ShellId) has an older instance of another build quit (`quit` closes the window first, so its place is written) and claims; the newest request wins (inferred), the oldest of the same build still wins as before (raised).
- **Checks:** `tools/build-test/run.sh` (two installs in temp dirs, private bus and Xvfb): service hand-over across installs with MAINPID, and the app replaced both ways and asked when it is the same build.

**Why:** an update has to show without the user knowing which process to quit; the service owns playback, so music hands over instead of stopping.

**Flaws:**
- Under systemd a switch may hand music over twice: sd-switch reloads the unit and the restarted daemon, seeing the old service a moment earlier, asks for a reload too (harmless: one more seamless hand-over).
- Identical binaries in two store paths count as another install (one needless hand-over or restart).
- The newest request wins: an old shell that was not restarted would replace a newer app with its older one (the shell's unit restarts on a switch, so only a hand-started old shell).
- A calendar edit in progress in the window is lost when another build replaces the app.
- The shell runs one more `qs list` per app toggle (a few ms).
- MAINPID handling is checked with a datagram listener, not a real systemd unit (no unit may be touched in checks).

**Open:** a live `home-manager switch` with music playing (the reload hand-over under the real unit); whether the shell itself should also replace a stale app it finds at start (today: only on the next open).

## Addendum (2026-11-24): a switch stopped the music
Source: you (2026-11-24: "every time I rebuild, my music crashes/stops") + inferred (the fix). Status: built on `music-switch`, not merged.

**What happened (the user's journal, 09:24, and the VM test on the old build):**
- One switch ran **three hand-overs within a second**: sd-switch's reload, then the restarted daemon (it saw the old service a moment before the first hand-over landed: "another install") and a third client each a `reload-or-restart`. `handover` waited for its new service, so systemd ran the reloads one after another, each replacing the one before while its player was still taking over. The VM test reproduces it on the old build: after the chain the last service runs but **does not play** (`playing: false`). That is the stop the user hears.
- **The unit's main process was "alien":** `handover` (ExecReload) spawned the new service as its own child, and the service sent `MAINPID` while that parent still lived, so systemd logged "Supervising process … which is not our child" and set `main_pid_alien` (systemd 261 `service.c`). For an alien main process systemd never waits on a stop (`unit_kill_context`: `return !is_alien`): SIGTERM and SIGKILL in the same instant, no save ("Killing process … with signal SIGKILL" twice). At 09:24:45 the Hyprland session itself ended (graphical-session.target stopped, logind closed session 1; not Spectra's doing), which is when that SIGKILL hit.
- Not the cause: sd-switch does honour `X-SwitchMethod=reload` with a changed unit file ("Reloading units: spectra-music.service"), so a stable `ExecStart` path is not needed.

**Decision:**
- `spectra-music handover` starts `serve --take-over --replace <pid of the service it saw>` and **exits at once**. The new service waits (≤ 5 s) until it was reparented to the user manager (a subreaper; `$MANAGERPID`, else "another parent than the first"), then sends `MAINPID`: systemd's own child, waited for on a stop like ExecStart's (`service/notify.rs`).
- **One take-over at a time:** an exclusive `flock` on `<socket>.takeover` (≤ 20 s) around the whole take-over. With `--replace`, a service that finds another pid on the socket by then exits ("was replaced already; nothing to hand over") before it sends `MAINPID`.
- `handover` does nothing when the service there is this very build (a reload with nothing new). `spectra-music restart` under systemd leaves `<socket>.restart`, so its reload goes ahead on the same build (mpv starts again).
- Calendar and home units stay as they are (restarted by sd-switch, once; the daemon then sees the same build). No vault unit on master.
- **Check:** `nix/vm/music-switch.nix` (flake check `vm-music-switch`): a NixOS VM, the music unit as the home-manager module makes it for two installs (A, and B: a copy of the binary behind its own wrapper), music from a local navidrome (silent tracks, `--ao=null`); the switch as sd-switch does it plus two more `reload-or-restart`; B plays on past A's position, `MainPID` is B, no "not our child", one hand-over, and a stop logs "music: stopping" without SIGKILL. On the old build it fails (not playing after the switch).

**Flaws:**
- A unit change with the same binary (only the unit's environment) no longer hands over; `spectra-music restart` applies it.
- `systemctl reload` now returns before the new service plays; a failing new service shows only in music/service.log (the old one plays on).
- The take-over lock does not wait for the player's own hand-over (the old mpv until the new one has the track): a deliberate `restart` right after a switch could still meet a hand-over in progress (one more seam, as before 108).

**Open:** a live `home-manager switch` on the user's machine with music playing.
