#!/usr/bin/env bash
# Focus test: the media widget's "Playing in" click takes you
# to the player's window. A fake browser MPRIS player on a private bus, the
# real daemon (SPECTRA_BIN, else target/debug/spectra) on a temp socket with
# a fake Hyprland (socat + hypr.sh), and a probe qs that does the click
# (Media.focusPlayer). The fake Hyprland must get
#   dispatch hl.dsp.focus({ window = "address:0xbeef" })
# for the window whose pid is the player's (its class matches nothing).
# Run in the dev shell: nix develop -c tools/media-clock-test/focus.sh
# Isolated: dbus-run-session, no Wayland/X/Hyprland, temp dirs; the real
# bus, compositor and daemon are never reached.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
qs=${QS:-$(command -v qs)}
bin=${SPECTRA_BIN:-$repo/target/debug/spectra}
[ -x "$bin" ] || {
    echo "focus.sh: no daemon at $bin (cargo build, or set SPECTRA_BIN)" >&2
    exit 1
}
py=$(nix build --no-link --print-out-paths --impure --expr \
    "with (builtins.getFlake \"git+file://$repo\").inputs.nixpkgs.legacyPackages.\${builtins.currentSystem}; python3.withPackages (p: [p.dbus-python p.pygobject3])")/bin/python3

rt=$(mktemp -d /tmp/smf.XXXXXX)
trap 'rm -r -- "$rt"' EXIT
mkdir -p "$rt/hypr/smf-fake" "$rt/state" "$rt/config/spectra" "$rt/home"
printf '[notifications]\nenable = false\n[weather]\nenable = false\n[screenshot]\nenable = false\n[record]\nenable = false\n[brightness]\nenable = false\n' >"$rt/config/spectra/config.toml"
: >"$rt/hypr.log"

env -u WAYLAND_DISPLAY -u DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE -u DBUS_SESSION_BUS_ADDRESS \
    dbus-run-session -- bash -c '
        set -u
        py=$1 here=$2 rt=$3 qs=$4 bin=$5
        pids=()
        "$py" "$here/fake_player.py" "$rt/start" frozen & pids+=($!)
        HYPR_LOG="$rt/hypr.log" PLAYER_PID_FILE="$rt/start.pid" \
            socat UNIX-LISTEN:"$rt/hypr/smf-fake/.socket.sock",fork SYSTEM:"$here/hypr.sh" 2>/dev/null & pids+=($!)
        socat UNIX-LISTEN:"$rt/hypr/smf-fake/.socket2.sock",fork SYSTEM:"sleep 600" 2>/dev/null & pids+=($!)
        env -i HOME="$rt/home" PATH="$PATH" XDG_RUNTIME_DIR="$rt" XDG_STATE_HOME="$rt/state" XDG_CACHE_HOME="$rt/cache" \
            XDG_CONFIG_HOME="$rt/config" SPECTRA_SOCKET="$rt/s" SPECTRA_CONFIG="$rt/config/spectra/config.toml" \
            HYPRLAND_INSTANCE_SIGNATURE=smf-fake DBUS_SYSTEM_BUS_ADDRESS="unix:path=$rt/no-system-bus" \
            DBUS_SESSION_BUS_ADDRESS="unix:path=$rt/no-session-bus" \
            "$bin" daemon >"$rt/daemon.log" 2>&1 & pids+=($!)
        for _ in $(seq 50); do [ -S "$rt/s" ] && break; sleep 0.1; done
        XDG_RUNTIME_DIR="$rt" XDG_STATE_HOME="$rt/state" SPECTRA_SOCKET="$rt/s" QT_QPA_PLATFORM=offscreen \
            timeout 6 "$qs" -p "$here/probe/focus.qml" >"$rt/qs.log" 2>&1 || true
        sleep 0.5
        kill "${pids[@]}" 2>/dev/null || true
        wait 2>/dev/null || true
    ' bash "$py" "$here" "$rt" "$qs" "$bin"

grep -o "FOCUS SENT.*" "$rt/qs.log" || {
    echo "FAIL: the probe sent nothing"
    tail -8 "$rt/qs.log"
    echo "--- daemon log"
    tail -20 "$rt/daemon.log"
    exit 1
}
grep "^dispatch" "$rt/hypr.log" || true
if grep -qx 'dispatch hl.dsp.focus({ window = "address:0xbeef" })' "$rt/hypr.log"; then
    echo "PASS: the player's window (by its pid) was focused"
else
    echo "FAIL: no focus dispatch for the player's window"
    echo "--- daemon log"
    tail -20 "$rt/daemon.log"
    exit 1
fi
