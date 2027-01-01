# shellcheck shell=bash
# load.sh's stage: the compositors, the fake system services, fake lights and
# the bar's entries. Sets sock (sway's), sig (the fake Hyprland's).

. "$repo/tools/plugins-qml-test/lib.sh"
start_sway "$rt" || exit 1
sig=router-fake
start_fake_hyprland "$rt" "$sig"

. "$repo/tools/lib/live/bus.sh"
live_system_bus "$rt"
"$fake" >"$rt/fake.log" 2>&1 &
"$power" --percent 64 >"$rt/power.log" 2>&1 &
sleep 1

# Brightness on against fakes only: a temp sysfs with a keyboard backlight
# (writes go to fake-radios' logind), and no real ddcutil or brightnessctl.
kbd=$rt/sys/class/leds/tpacpi::kbd_backlight
mkdir -p "$kbd" "$rt/fakebin"
echo 1 >"$kbd/brightness"
echo 2 >"$kbd/max_brightness"
for c in ddcutil brightnessctl; do
    printf '#!/bin/sh\necho "fake %s $*" >&2\nexit 1\n' "$c" >"$rt/fakebin/$c"
    chmod +x "$rt/fakebin/$c"
done
export SPECTRA_SYSFS=$rt/sys PATH=$rt/fakebin:$PATH
sed -i '/^\[brightness\]$/{n;s/enable = false/enable = true/}' "$SPECTRA_CONFIG"

# The bar's status entry and the Wi-Fi settings page: the consumers of network@1
# (the status pill holds the battery item too).
printf '\n[bar]\nentries = ["workspaces", "spacer", "tray", "status", "audio", "modes"]\n' >>"$SPECTRA_CONFIG"
# Minimal's layout wins over it (198): a group, the clock's view, the
# weather item (off here: no space), the privacy node's views and an id
# nothing fills (warned once).
printf '\n[designs.minimal.layout]\nbar = ["workspaces", "privacy", "sharing", "spacer", "tray", "status", ["wifi", "battery"], "audio", "weather", "nothing-here", "clock", "modes"]\n' >>"$SPECTRA_CONFIG"
