#!/usr/bin/env bash
# Launcher tests (095), in qs, off-screen and isolated (no Wayland, Hyprland,
# session or system bus: nothing is run, set or copied for real):
#   keys.qml   master's key bindings in apps mode (051) still do what they
#              did; the wallpaper mode's keys (Pictures and Sets tabs)
#   reopen.qml opening again starts at the top, first row selected, with no
#              slide from where it was left (rows, filtered, calc, plugins)
#   shell.qml  modes.js, then a keyboard probe of the modes: wallpaper strip
#              and monitor chips, the countdown, the calculator rows
#   e2e.qml    the calculator and the commands through the real daemon
#              (temp socket and config, a fake Hyprland on socat)
#   lag.qml    (only when asked: `lag`) key repeat at 30/s through the
#              wallpaper strip with the real daemon and its thumbnail cache,
#              cold then warm; on a private Xvfb (-nolisten unix) with Mesa
#              llvmpipe as the gallery. Pictures: LAG_DIR (200 4K JPEGs make
#              it realistic), else 200 generated here (magick, hard links)
# nix develop -c tools/launcher-test/run.sh [shell dir] [keys|shell|e2e ...]
# The shell dir (default: this repo's shell/) lets keys.qml run against
# another tree, e.g. master's: git archive master shell | tar -x -C <dir>.
# e2e needs the daemon: SPECTRA_BIN, else target/debug/spectra (cargo build).
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
tree=$(cd "${1:-$repo/shell}" && pwd)
shift || true
tests=("${@:-keys reopen shell e2e}")
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "run.sh: qs not found (run in nix develop or set QS)" >&2
    exit 1
}
rt=$(mktemp -d /tmp/lt.XXXXXX)
pids=()
cleanup() {
    for p in "${pids[@]}"; do kill "$p" 2>/dev/null || true; done
    rm -rf "$rt"
}
trap cleanup EXIT
mkdir "$rt/cfg"
cp "$here"/*.qml "$rt/cfg/"
ln -s "$tree" "$rt/cfg/shell"

display=(QT_QPA_PLATFORM=offscreen)
run_qs() { # <file> <tag> [timeout s]
    env -i HOME="$rt/home" PATH="$PATH" XDG_RUNTIME_DIR="$rt" XDG_STATE_HOME="$rt/state" \
        XDG_CACHE_HOME="$rt/cache" XDG_CONFIG_HOME="$rt/config" "${display[@]}" \
        SPECTRA_SOCKET="$rt/s" SPECTRA_FONT_DIR="$repo/shell/assets/fonts" \
        timeout "${3:-40}" "$qs" -p "$rt/cfg/$1" 2>&1 | grep -E "$2|ERROR|TypeError|ReferenceError|Unable to assign|Cannot assign" | sed "s/.*$2/$2/" || true
}

# A private X server for the lag probe (the gallery's way: abstract socket
# only, never a file in /tmp/.X11-unix).
start_xvfb() {
    # A private display (tools/lib/xvfb.sh: 90+, never one in use).
    . "$here/../lib/xvfb.sh"
    xvfb_up 1920x1200x24 "$rt/xvfb.log" || exit 1
    pids+=($XVFB_PID)
    display=(DISPLAY="$XVFB_DISPLAY" QT_QPA_PLATFORM=xcb LIBGL_ALWAYS_SOFTWARE=1)
}

walls=""
lag_pictures() {
    if [ -n "${LAG_DIR:-}" ]; then
        walls=$(cd "$LAG_DIR" && pwd)
        return
    fi
    walls="$rt/walls"
    mkdir -p "$walls"
    for i in 0 1 2 3 4 5 6 7 8 9; do magick -size 3840x2160 plasma:fractal -quality 92 "$walls/base$i.jpg" & done
    wait
    for i in $(seq 0 199); do ln "$walls/base$((i % 10)).jpg" "$walls/w$(printf %03d "$i").jpg"; done
    rm "$walls"/base*.jpg
}

start_daemon() {
    local bin=${SPECTRA_BIN:-$repo/target/debug/spectra}
    [ -x "$bin" ] || {
        echo "run.sh: no daemon at $bin (cargo build, or set SPECTRA_BIN)" >&2
        return 1
    }
    local sig=lt-fake hypr="$rt/hypr/lt-fake"
    mkdir -p "$hypr" "$rt/config/spectra" "$rt/home"
    socat UNIX-LISTEN:"$hypr/.socket.sock",fork SYSTEM:'echo []' 2>/dev/null &
    pids+=($!)
    socat UNIX-LISTEN:"$hypr/.socket2.sock",fork SYSTEM:'sleep 600' 2>/dev/null &
    pids+=($!)
    printf '[notifications]\nenable = false\n[weather]\nenable = false\n[screenshot]\nenable = false\n[record]\nenable = false\n[brightness]\nenable = false\n' >"$rt/config/spectra/config.toml"
    if [ -n "$walls" ]; then printf '[wallpaper]\ndir = "%s"\n' "$walls" >>"$rt/config/spectra/config.toml"; fi
    # The lag probe also drives the wallpaper theme (098): the preview it
    # makes is followed, and the daemon logs each scheme it makes.
    if [ -n "$walls" ]; then printf '[theme]\nsource = "wallpaper"\n' >>"$rt/config/spectra/config.toml"; fi
    env -i HOME="$rt/home" PATH="$PATH" XDG_RUNTIME_DIR="$rt" XDG_STATE_HOME="$rt/state" XDG_CACHE_HOME="$rt/cache" \
        SPECTRA_THEME_DEBUG=1 \
        XDG_CONFIG_HOME="$rt/config" SPECTRA_SOCKET="$rt/s" SPECTRA_CONFIG="$rt/config/spectra/config.toml" \
        HYPRLAND_INSTANCE_SIGNATURE="$sig" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$rt/no-system-bus" \
        DBUS_SESSION_BUS_ADDRESS="unix:path=$rt/no-session-bus" \
        "$bin" daemon >"$rt/daemon.log" 2>&1 &
    pids+=($!)
    for _ in $(seq 50); do
        [ -S "$rt/s" ] && return 0
        sleep 0.1
    done
    echo "run.sh: the daemon did not start:" >&2
    tail -20 "$rt/daemon.log" >&2
    return 1
}

status=0
for t in ${tests[*]}; do
    case $t in
    keys) out=$(run_qs keys.qml KEYS) ;;
    reopen) out=$(run_qs reopen.qml REOPEN) ;;
    shell) out=$(run_qs shell.qml LAUNCHER) ;;
    e2e)
        start_daemon || {
            status=1
            continue
        }
        out=$(run_qs e2e.qml "LAUNCHER E2E")
        ;;
    lag)
        lag_pictures
        start_daemon || {
            status=1
            continue
        }
        start_xvfb
        out=$(run_qs lag.qml LAG 300)
        out+=$'\n'"LAG theme schemes made: $(grep -c 'theme: scheme published' "$rt/daemon.log" || true)"
        out+=$'\n'"$(grep -E 'theme: (scheme published|not analysed|every wallpaper)' "$rt/daemon.log" | tail -3 || true)"
        ;;
    *)
        echo "run.sh: unknown test $t" >&2
        status=1
        continue
        ;;
    esac
    echo "$out"
    if ! grep -qE "(KEYS|REOPEN|LAUNCHER|LAUNCHER E2E|LAG) OK" <<<"$out"; then
        status=1
        [ "$t" = e2e ] && {
            echo "daemon log:"
            tail -20 "$rt/daemon.log"
        }
    fi
done
exit $status
