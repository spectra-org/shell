#!/usr/bin/env bash
# The bluetooth node in a real shell with a real pointer and keyboard, on the
# live harness (tools/lib/live.sh) against a fake BlueZ (fake-radios). Checks
# the bar's Bluetooth item (indicator@1), its popout's device list (hover and
# click), disconnect and connect, the power switch, a pairing that asks to
# confirm a code and one that asks for a PIN typed into the pinned popout,
# each read back from the fake BlueZ and bluetooth@1, and `spectra graph`.
# Screenshots and logs land in the out dir.
#   nix develop -c tools/bluetooth-live-test/run.sh [out dir under /tmp/claude-$UID]
# BT_SHELL_DIR: another shell tree. Needs what tools/wifi-live-test needs (a
# built spectra and fake-radios, Hyprland as BT_HYPRLAND or on PATH). Never
# the real BlueZ: fake-radios refuses to run without the private
# DBUS_SYSTEM_BUS_ADDRESS.
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
. "$here/../lib/live.sh"
live_init bluetooth-live BT "$0" "$@"

fake=$(live_example FAKE_RADIOS fake-radios spectra-radios)
"$fake" >"$rt/fake.log" 2>&1 &

live_hypr
live_bar '"bluetooth", "spacer"'
live_shell
live_pointer
live_keyboard
live_bar_on_left
. "$here/scenario.sh"
scenario
live_finish
