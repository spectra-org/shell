#!/usr/bin/env bash
# The power node (197) in a real shell, on the live harness
# (tools/lib/live.sh): fake-power (fake UPower and power-profiles-daemon) and
# fake-radios (fake NetworkManager, BlueZ and logind) on the private system
# bus. Checks the bar's battery item (indicator@1) through discharging,
# charging and critical, its popout (hover, pinned) with the profile switch,
# the low and critical notices, the lock's battery card and `spectra graph`.
# No power action is ever sent; the real UPower and logind are not reached.
# Screenshots and logs land in the out dir.
#   nix develop -c tools/battery-live-test/run.sh [out dir under /tmp/claude-$UID]
# BATTERY_SHELL_DIR: another shell tree (default this one's shell/).
# Needs what tools/wifi-live-test needs. No flake check (a render node, user
# namespaces): run it after touching nodes/power, crates/power's node or the
# bar's indicators.
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
. "$here/../lib/live.sh"
live_init battery-live BATTERY "$0" "$@"

fake=$(live_example FAKE_RADIOS fake-radios spectra-radios)
power=$(live_example FAKE_POWER fake-power spectra-power)
"$fake" >"$rt/fake.log" 2>&1 &
# "<percent> <UPower state>": 1 charging, 2 discharging.
echo "64 2" >"$rt/battery"
"$power" --percent 64 --control "$rt/battery" >"$rt/power.log" 2>&1 &

live_hypr
# The sandbox's config turns notifications off; the notices are checked here.
sed -i '/^\[notifications\]$/{n;s/enable = false/enable = true/}; s/^fingerprint = "off"$/&\nentries = ["clock", "date", "password", "battery"]/' "$SPECTRA_CONFIG"
live_bar '"battery", "status", "spacer"'
live_shell
live_pointer
live_keyboard
live_bar_on_left
. "$here/scenario.sh"
scenario
live_finish
