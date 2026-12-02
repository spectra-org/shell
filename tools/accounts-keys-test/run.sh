#!/usr/bin/env bash
# Keys probe for the accounts kit's steps (AccountFlow): the real music and
# vault add steps in a window, real key presses (QtTest's TestEvent), and
# what they did (PROBE lines). Isolated like the gallery: a private Xvfb
# (-nolisten unix), temporary XDG dirs, no D-Bus, no daemon, no service.
#   nix develop -c tools/accounts-keys-test/run.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "run.sh: qs not found (run in nix develop or set QS)" >&2
    exit 1
}
. "$repo/tools/lib/xvfb.sh"
rt=$(mktemp -d "${TMPDIR:-/tmp}/acck.XXXX")
xpid=""
cleanup() {
    [ -n "$xpid" ] && {
        kill "$xpid" 2>/dev/null || true
        wait "$xpid" 2>/dev/null || true
    }
    rm -r -- "$rt"
}
trap cleanup EXIT
xvfb_up 1600x1000x24 "$rt/xvfb.log"
xpid=$XVFB_PID
env -i HOME="$HOME" PATH="$PATH" LANG="${LANG:-C.UTF-8}" XDG_RUNTIME_DIR="$rt" XDG_CACHE_HOME="$rt/c" \
    XDG_STATE_HOME="$rt/s" DISPLAY="$XVFB_DISPLAY" QT_QPA_PLATFORM=xcb LIBGL_ALWAYS_SOFTWARE=1 \
    SPECTRA_SOCKET="$rt/none.sock" SPECTRA_FONT_DIR="${SPECTRA_FONT_DIR:-$repo/shell/assets/fonts}" \
    timeout 60 "$qs" -p "$here/shell.qml" >"$rt/log" 2>&1 || true
grep -E "PROBE|WARN|ERROR|TypeError|ReferenceError" "$rt/log" |
    grep -vE "DBus|HYPRLAND|wl_display|Socket|IPC server" || true
