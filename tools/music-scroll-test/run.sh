#!/usr/bin/env bash
# Scroll probe for the music app: loads the real MusicApp with a large
# fake library on a private Xvfb and prints, per page (Home, Songs, Albums),
# the px one mouse-wheel notch moves, a fast spin, a notch over a Home shelf
# and frame times while scrolling. See shell.qml.
# Isolated like the gallery: a private Xvfb (-nolisten unix: never touches
# /tmp/.X11-unix), temporary XDG dirs, no D-Bus session, no daemon, no
# music service.
#   nix develop -c tools/music-scroll-test/run.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "run.sh: qs not found (run in nix develop or set QS)" >&2
    exit 1
}
xvfb=$(command -v Xvfb || true)
[ -n "$xvfb" ] || {
    echo "run.sh: no Xvfb (run in nix develop)" >&2
    exit 1
}
fonts=${SPECTRA_FONT_DIR:-$repo/shell/assets/fonts}
rt=$(mktemp -d "${TMPDIR:-/tmp}/spectra-scroll.XXXXXX")
xpid=""
cleanup() {
    [ -n "$xpid" ] && {
        kill "$xpid" 2>/dev/null || true
        wait "$xpid" 2>/dev/null || true
    }
    rm -r "$rt"
}
trap cleanup EXIT
# A private display (tools/lib/xvfb.sh: 90+, never one in use).
. "$here/../lib/xvfb.sh"
xvfb_up 1920x1200x24 "$rt/xvfb.log" || exit 1
xpid=$XVFB_PID
log=$(env -i HOME="$HOME" PATH="$PATH" LANG="${LANG:-C.UTF-8}" \
    XDG_RUNTIME_DIR="$rt" XDG_CACHE_HOME="$rt/cache" XDG_STATE_HOME="$rt/state" XDG_CONFIG_HOME="$rt/config" \
    DISPLAY="$XVFB_DISPLAY" QT_QPA_PLATFORM=xcb LIBGL_ALWAYS_SOFTWARE=1 \
    SPECTRA_SOCKET="$rt/no-daemon.sock" SPECTRA_MUSIC_CONFIG="$rt/music.toml" SPECTRA_FONT_DIR="$fonts" \
    timeout 120 "$qs" -p "$here/shell.qml" 2>&1) || true
grep -E "SCROLL|ERROR|TypeError|ReferenceError" <<<"$log" | sed 's/.*SCROLL/SCROLL/'
grep -q "SCROLL DONE" <<<"$log"
