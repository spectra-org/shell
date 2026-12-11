#!/usr/bin/env bash
# The welcome's steps and frame (173, WV1) in qs, off-screen and isolated (no
# Wayland, Hyprland, session bus or daemon): the steps taken once at open
# (the room step that stops applying stays, nothing jumps back to step 1),
# a step found later appended before the checks, the reader's answer
# awaited at most 1 s; the card, the bands and the buttons in the same
# places on every step. nix develop -c tools/welcome-ui-test/run.sh [shell dir]
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
tree=$(cd "${1:-$repo/shell}" && pwd)
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "run.sh: qs not found (run in nix develop or set QS)" >&2
    exit 1
}
rt=$(mktemp -d "${TMPDIR:-/tmp}/spectra-welcome-ui.XXXXXX")
trap 'rm -rf "$rt"' EXIT
mkdir "$rt/cfg"
cp "$here/shell.qml" "$rt/cfg/"
ln -s "$tree" "$rt/cfg/shell"
log=$(env -i HOME="$rt/home" PATH="$PATH" XDG_RUNTIME_DIR="$rt" XDG_STATE_HOME="$rt/state" \
    XDG_CACHE_HOME="$rt/cache" XDG_CONFIG_HOME="$rt/config" QT_QPA_PLATFORM=offscreen \
    SPECTRA_SOCKET="$rt/s" SPECTRA_FONT_DIR="$repo/shell/assets/fonts" \
    DBUS_SYSTEM_BUS_ADDRESS="unix:path=$rt/no-bus" DBUS_SESSION_BUS_ADDRESS="unix:path=$rt/no-bus" \
    timeout 40 "$qs" -p "$rt/cfg/shell.qml" 2>&1) || true
grep -E "WELCOME|ERROR|TypeError|ReferenceError|Unable to assign|Cannot assign" <<<"$log" | sed 's/.*WELCOME/WELCOME/'
grep -q "WELCOME OK" <<<"$log"
