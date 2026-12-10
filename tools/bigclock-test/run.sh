#!/usr/bin/env bash
# The big clock (163) never moves when a dock or the bar changes its zone:
# the real BigClockWidget on two outputs (2560 × 1440 and 1536 × 960) of a
# headless sway in tools/sandbox, with a fake dock that reserves 0, then
# 384 px, then 0 again on each (probe.qml). Checks the clock's window covers
# the whole output and its face keeps its place, while a control window
# that respects the zone shrinks. Prints the face's place per output.
#   nix develop -c tools/bigclock-test/run.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../lib/sandbox.sh"
sandbox_reexec "$0" "$@"

rt=$XDG_RUNTIME_DIR
printf 'xwayland disable\noutput HEADLESS-1 resolution 2560x1440 position 0 0\noutput HEADLESS-2 resolution 1536x960 position 2560 0\n' >"$rt/sway.conf"
WLR_RENDERER=pixman WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 WLR_HEADLESS_OUTPUTS=2 \
    sway -c "$rt/sway.conf" >"$rt/sway.log" 2>&1 &
for _ in $(seq 100); do
    [ -S "$rt/wayland-1" ] && break
    sleep 0.1
done
[ -S "$rt/wayland-1" ] || {
    echo "bigclock-test: sway did not start" >&2
    cat "$rt/sway.log" >&2
    exit 1
}
log=$(QT_QUICK_BACKEND=software WAYLAND_DISPLAY=wayland-1 QT_QPA_PLATFORM=wayland NO_AT_BRIDGE=1 \
    SPECTRA_SOCKET="$rt/no-daemon.sock" timeout 60 qs -p "$here/probe.qml" 2>&1) || true
grep -E "CLOCKTEST|ERROR|TypeError|ReferenceError|SyntaxError" <<<"$log" | sed 's/.*CLOCKTEST/CLOCKTEST/'
grep -q "CLOCKTEST OK" <<<"$log"
