#!/usr/bin/env bash
# The bar's Wi-Fi popout and the Wi-Fi settings page with a real pointer and
# keyboard, on the live harness (tools/lib/live.sh) against a fake
# NetworkManager (fake-radios). Opens the popout by hover and by click, picks
# the secured Neighbour-5G, types a password without clicking the field and
# presses Enter; fails unless the popout stayed open and NetworkManager got
# exactly the typed password (the field had the keyboard). The same on
# Settings › Wi-Fi. Screenshots and logs land in the out dir.
#   nix develop -c tools/wifi-live-test/run.sh [out dir under /tmp/claude-$UID]
# WIFI_SHELL_DIR: another shell tree (default this one's shell/).
# WIFI_STRESS=<rounds>: instead, picks the row that many times with varied
# timing (scenario.sh, stress).
# Needs: a built spectra and fake-radios (SPECTRA_BIN / FAKE_RADIOS, else
# $CARGO_TARGET_DIR/debug/…), Hyprland 0.57+ (WIFI_HYPRLAND, else on PATH),
# labwc, wlr-randr, wtype, grim, python3 with pywayland and the
# wlr-virtual-pointer XML (DEMO_VPTR_XML, else on XDG_DATA_DIRS); the
# harness fetches the missing tools from the flake's nixpkgs before the
# sandbox. Needs a render node (the nested Hyprland's Wayland backend) and
# user namespaces, so it is no flake check: run it after touching the bar
# popout, its focus grab or the Wi-Fi cards.
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
. "$here/../lib/live.sh"
live_init wifi-live WIFI "$0" "$@"

fake=$(live_example FAKE_RADIOS fake-radios spectra-radios)
psk=sentinel-psk-4711
FAKE_RADIOS_EXPECT_PSK=$psk "$fake" >"$rt/fake.log" 2>&1 &

live_hypr
live_bar '"status", "spacer"'
live_shell
live_pointer
live_keyboard
live_bar_on_left
# WIFI_LOAD=<n>: n busy loops beside the shell, so its frames come late.
for _ in $(seq "${WIFI_LOAD:-0}"); do
    while :; do :; done &
done
. "$here/scenario.sh"
if [ -n "${WIFI_STRESS:-}" ]; then stress "$WIFI_STRESS"; else scenario; fi
live_finish
