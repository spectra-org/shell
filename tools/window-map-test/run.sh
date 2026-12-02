#!/usr/bin/env bash
# The windows that draw nothing at idle map only while shown (148): opens and
# closes the bar popout, history drawer, OSD drawer, stats panel and widget
# dock (the real design files, fake daemon state) on a headless sway in
# tools/sandbox, and checks each maps at the open, slides in and out on
# screen and unmaps after its slide out (probe.qml). Prints the trigger ->
# first frame time. --gpu: sway and qs on a GPU render node (GLES) instead
# of software rendering (MAPTEST_RHI=vulkan: qs on Vulkan).
#   nix develop -c tools/window-map-test/run.sh [--gpu]
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../lib/sandbox.sh"
sandbox_reexec "$0" "$@"

gpu=0
[ "${1:-}" = --gpu ] && gpu=1
rt=$XDG_RUNTIME_DIR
printf 'xwayland disable\noutput HEADLESS-1 resolution 2560x1440\n' >"$rt/sway.conf"
if [ "$gpu" = 1 ]; then
    node=$(ls /dev/dri/renderD* 2>/dev/null | head -1)
    [ -n "$node" ] || {
        echo "window-map-test: no GPU render node" >&2
        exit 1
    }
    renderer=(WLR_RENDERER=gles2 WLR_RENDER_DRM_DEVICE="$node")
    quick=()
else
    renderer=(WLR_RENDERER=pixman)
    quick=(QT_QUICK_BACKEND=software)
fi
env "${renderer[@]}" WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 WLR_HEADLESS_OUTPUTS=1 \
    sway -c "$rt/sway.conf" >"$rt/sway.log" 2>&1 &
for _ in $(seq 100); do
    [ -S "$rt/wayland-1" ] && break
    sleep 0.1
done
[ -S "$rt/wayland-1" ] || {
    echo "window-map-test: sway did not start" >&2
    cat "$rt/sway.log" >&2
    exit 1
}
log=$(env "${quick[@]}" WAYLAND_DISPLAY=wayland-1 QT_QPA_PLATFORM=wayland NO_AT_BRIDGE=1 \
    SPECTRA_SOCKET="$rt/no-daemon.sock" mesa_glthread=false ${MAPTEST_RHI:+QSG_RHI_BACKEND=$MAPTEST_RHI} \
    timeout 60 qs -p "$here/probe.qml" 2>&1) || true
grep -E "MAPTEST|ERROR|TypeError|ReferenceError|SyntaxError" <<<"$log" | sed 's/.*MAPTEST/MAPTEST/'
grep -q "MAPTEST OK" <<<"$log"
