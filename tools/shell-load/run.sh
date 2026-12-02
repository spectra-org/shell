#!/usr/bin/env bash
# Loads an installed shell tree (the package's share/spectra/shell) with qs on
# a headless sway and fails on any QML load error in qs's log. The flake check
# `shell-load` runs it; by hand:
#   nix build .#default.spectra-shell-files  (or a package's share/spectra/shell)
#   env -u WAYLAND_DISPLAY -u DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE \
#     nix develop -c tools/shell-load/run.sh <shell-dir> [seconds]
# Needs qs, sway and dbus-run-session on PATH (the dev shell has them). Everything runs on a private
# bus with its own XDG_RUNTIME_DIR, HOME and SPECTRA_SOCKET (no daemon: the
# shell keeps retrying the socket); sway has no Xwayland.
set -euo pipefail

shell=${1:?usage: run.sh <shell-dir> [seconds]}
secs=${2:-8}
[ -f "$shell/shell.qml" ] || {
    echo "shell-load: no shell.qml in $shell" >&2
    exit 2
}

if [ "${SHELL_LOAD_INNER:-}" != 1 ]; then
    [ -z "${WAYLAND_DISPLAY:-}${DISPLAY:-}${HYPRLAND_INSTANCE_SIGNATURE:-}" ] || {
        echo "shell-load: unset WAYLAND_DISPLAY, DISPLAY, HYPRLAND_INSTANCE_SIGNATURE" >&2
        exit 2
    }
    t=$(mktemp -d)
    # No service dirs: nothing (portals, AT-SPI) is activated on the private bus.
    cat >"$t/bus.conf" <<EOF
<busconfig>
  <type>session</type>
  <listen>unix:dir=$t</listen>
  <auth>EXTERNAL</auth>
  <policy context="default">
    <allow send_destination="*" eavesdrop="true"/>
    <allow eavesdrop="true"/>
    <allow own="*"/>
  </policy>
</busconfig>
EOF
    SHELL_LOAD_INNER=1 SHELL_LOAD_TMP=$t exec env -u DBUS_SESSION_BUS_ADDRESS \
        dbus-run-session --config-file="$t/bus.conf" -- bash "$0" "$@"
fi

t=$SHELL_LOAD_TMP
sway_pid=
qs_pid=
cleanup() {
    [ -n "$qs_pid" ] && kill "$qs_pid" 2>/dev/null || true
    [ -n "$sway_pid" ] && kill "$sway_pid" 2>/dev/null || true
    wait 2>/dev/null || true
    rm -rf -- "$t"
}
trap cleanup EXIT

mkdir -p "$t/run" "$t/home" "$t/state" "$t/config"
chmod 700 "$t/run"
export XDG_RUNTIME_DIR=$t/run HOME=$t/home XDG_STATE_HOME=$t/state \
    XDG_CONFIG_HOME=$t/config XDG_CACHE_HOME=$t/home/.cache XDG_DATA_HOME=$t/home/.local/share

printf 'xwayland disable\noutput HEADLESS-1 resolution 1920x1080\n' >"$t/sway.conf"
WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 WLR_HEADLESS_OUTPUTS=1 \
    sway -c "$t/sway.conf" >"$t/sway.log" 2>&1 &
sway_pid=$!
sock=
for _ in $(seq 100); do
    sock=$(cd "$t/run" && ls wayland-* 2>/dev/null | grep -v lock | head -1) || true
    [ -n "$sock" ] && break
    kill -0 "$sway_pid" 2>/dev/null || break
    sleep 0.1
done
[ -n "$sock" ] || {
    echo "shell-load: sway did not start" >&2
    cat "$t/sway.log" >&2
    exit 1
}

WAYLAND_DISPLAY=$sock QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software NO_AT_BRIDGE=1 \
    SPECTRA_SOCKET=$t/s SPECTRA_LOCK_PREVIEW=1 \
    qs -p "$shell/shell.qml" >"$t/qs.log" 2>&1 &
qs_pid=$!
sleep "$secs"
alive=1
kill -0 "$qs_pid" 2>/dev/null || alive=0

log=$(sed 's/\x1b\[[0-9;]*m//g' "$t/qs.log")
# Any message with a QML location is a load or binding error (a clean load has
# none); the rest are the load failures qs reports without one.
bad=$(grep -E '\.qml:[0-9]+(:[0-9]+)?:|is not a type|is not installed|Type [^ ]+ unavailable|Failed to load|ReferenceError|TypeError|SyntaxError' <<<"$log" || true)
fail=
[ -n "$bad" ] && fail="QML errors"
grep -q 'Configuration Loaded' <<<"$log" || fail="${fail:+$fail, }no \"Configuration Loaded\""
[ "$alive" = 1 ] || fail="${fail:+$fail, }qs exited"
if [ -n "$fail" ]; then
    echo "shell-load: FAIL ($fail) loading $shell" >&2
    [ -n "$bad" ] && printf '%s\n' "$bad" >&2
    echo "--- qs log ---" >&2
    grep -v -E 'GlobalShortcut|hyprland_global_shortcuts|ServerNotFoundError' <<<"$log" >&2 || true
    exit 1
fi
echo "shell-load: ok ($shell loaded, no QML errors in ${secs} s)"
