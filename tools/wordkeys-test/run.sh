#!/usr/bin/env bash
# Ctrl+Backspace / Ctrl+Delete probe: real key presses (QtTest) on the shared
# Field (plain and password), the vault's secret field and the lock view,
# in a private Xvfb (-nolisten unix), temp XDG dirs, no daemon, no D-Bus.
#   nix develop -c tools/wordkeys-test/run.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "run.sh: qs not found (run in nix develop or set QS)" >&2
    exit 1
}
. "$repo/tools/lib/xvfb.sh"
rt=$(mktemp -d "${TMPDIR:-/tmp}/wordk.XXXX")
xpid=""
cleanup() {
    [ -n "$xpid" ] && {
        kill "$xpid" 2>/dev/null || true
        wait "$xpid" 2>/dev/null || true
    }
    rm -r -- "$rt"
}
trap cleanup EXIT
mkdir "$rt/cfg"
cp "$here/shell.qml" "$rt/cfg/"
ln -s "$repo/shell" "$rt/cfg/shell"
ln -s "$repo/apps/vault/shell" "$rt/cfg/vault"
xvfb_up 1200x800x24 "$rt/xvfb.log"
xpid=$XVFB_PID
env -i HOME="$HOME" PATH="$PATH" LANG="${LANG:-C.UTF-8}" XDG_RUNTIME_DIR="$rt" XDG_CACHE_HOME="$rt/c" \
    XDG_STATE_HOME="$rt/s" DISPLAY="$XVFB_DISPLAY" QT_QPA_PLATFORM=xcb LIBGL_ALWAYS_SOFTWARE=1 \
    SPECTRA_SOCKET="$rt/none.sock" SPECTRA_FONT_DIR="${SPECTRA_FONT_DIR:-$repo/shell/assets/fonts}" \
    timeout 40 "$qs" -p "$rt/cfg/shell.qml" >"$rt/log" 2>&1 || true
grep -E "WORDKEYS|ERROR|TypeError|ReferenceError|Unable to assign" "$rt/log" | sed 's/.*WORDKEYS/WORDKEYS/' || true
grep -q "WORDKEYS OK" "$rt/log"
