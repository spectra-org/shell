#!/usr/bin/env bash
# The brightness node (197) in a real shell, on the live harness
# (tools/lib/live.sh), with FAKE lights only: a temp sysfs tree
# (SPECTRA_SYSFS: a panel and a keyboard backlight), fake ddcutil and
# brightnessctl first on PATH and a fake logind (fake-radios) for the writes.
# Checks the brightness and keyboard backlight keys (the globals, on the
# nested Hyprland), the OSD and its wheel, another tool's write to the panel,
# the CLI and `spectra graph`; every write is read back from the fakes.
# Screenshots and logs land in the out dir.
#   nix develop -c tools/brightness-live-test/run.sh [out dir under /tmp/claude-$UID]
# Needs what tools/wifi-live-test needs. No flake check (a render node, user
# namespaces): run it after touching nodes/brightness, crates/brightness or
# the OSD.
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
. "$here/../lib/live.sh"
live_init brightness-live BRIGHTNESS "$0" "$@"
. "$here/lights.sh"

fake=$(live_example FAKE_RADIOS fake-radios spectra-radios)
"$fake" >"$rt/fake.log" 2>&1 &

live_hypr 'hl.monitor({ output = "eDP-1", mode = "1920x1080", position = "1920x0", scale = "1" })'
# The sandbox turns brightness off: on again, against the fakes above.
sed -i '/^\[brightness\]$/{n;s/enable = false/enable = true/}' "$SPECTRA_CONFIG"
grep -A1 '^\[brightness\]$' "$SPECTRA_CONFIG" | grep -q 'enable = true'
live_bar '"spacer"'
printf '\n[compat]\ncaelestia_shortcuts = true\n' >>"$SPECTRA_CONFIG"
live_shell
live_pointer
. "$here/scenario.sh"
scenario
# The displays layer warns of a binding loop when a monitor is hotplugged (not
# brightness's).
expect_no_qml_errors 'designs/minimal/displays/'
live_finish
