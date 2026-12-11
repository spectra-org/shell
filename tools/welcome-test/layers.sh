#!/usr/bin/env bash
# Which of two Overlay layers with exclusive keyboard is drawn on top and gets
# the keys (173: the polkit sheet over the welcome while a finger is added):
# a nested Hyprland in a headless labwc, in tools/sandbox and the demo's
# device jail (tools/demo/stage.sh), with tools/welcome-test/layers.qml.
# Prints the layer order, the centre pixel's colour and the key focus.
#   nix shell nixpkgs#labwc nixpkgs#wlr-randr nixpkgs#wtype -c nix develop -c tools/welcome-test/layers.sh
set -euo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
if [ "${SPECTRA_SANDBOX:-}" != 1 ]; then
    LAYERS_HYPRLAND=$(readlink -f "$(command -v Hyprland)")
    export LAYERS_HYPRLAND
fi
. "$here/../lib/sandbox.sh"
sandbox_reexec "$0" "$@"
. "$here/../demo/stage.sh"
node=
for n in /dev/dri/renderD*; do [ -e "$n" ] && node=$n && break; done
jail_reexec "$node" "$(readlink -f "$0")" "$@"
rt=$XDG_RUNTIME_DIR
host_up "$rt" "$node"
hypr_config "$rt/hyprland.lua"
hypr_up "$rt" "$LAYERS_HYPRLAND" "$rt/hyprland.lua"
pixel() {
    WAYLAND_DISPLAY=$HYPR_WL grim -g "960,540 1x1" -t ppm - | tail -c 3 | od -An -tx1 | tr -d ' \n'
}
layers() {
    hyprctl -i "$HYPR_SIG" layers -j | jq -c '[.[] | .levels["3"][]? | .namespace]'
}
mkdir -p "$rt/cfg"
cp "$here/layers.qml" "$rt/cfg/shell.qml"
env WAYLAND_DISPLAY=$HYPR_WL HYPRLAND_INSTANCE_SIGNATURE=$HYPR_SIG QT_QPA_PLATFORM=wayland \
    qs -p "$rt/cfg/shell.qml" >"$rt/qs.log" 2>&1 &
sleep 1.5
echo "1.5 s, the welcome alone: overlay $(layers), centre #$(pixel)"
WAYLAND_DISPLAY=$HYPR_WL wtype a || echo "(wtype failed)"
sleep 1.5
echo "3 s, polkit mapped after it: overlay $(layers), centre #$(pixel)"
WAYLAND_DISPLAY=$HYPR_WL wtype b || echo "(wtype failed)"
sleep 4.5
echo "7.5 s, the welcome mapped again: overlay $(layers), centre #$(pixel)"
WAYLAND_DISPLAY=$HYPR_WL wtype c || echo "(wtype failed)"
sleep 0.5
grep LAYERS "$rt/qs.log" | sed 's/.*LAYERS/qs:/'
