#!/usr/bin/env bash
# The router with its first nodes (196) in a real shell: inside tools/sandbox
# a headless sway, a fake Hyprland, a private system bus with fake-radios
# (fake NetworkManager, logind and BlueZ) and fake-power (fake UPower and
# power-profiles-daemon), and `spectra shell` with this tree's nodes and a
# probe node. Fails unless every group in probes/ passes: its nodes run and
# its contracts are live in `spectra graph`, the probe's commands reach them
# (the power actions reach the fake logind only), there is no QML error in the
# log, and a password a QML node sends to network@1 never shows up on the
# daemon's socket.
#   nix develop -c tools/router-test/load.sh [seconds]   (a built spectra,
#   fake-radios and fake-power: SPECTRA_BIN / FAKE_RADIOS / FAKE_POWER, else
#   $CARGO_TARGET_DIR/debug/…)
set -euo pipefail
. "$(dirname "$(readlink -f "$0")")/../lib/sandbox.sh"
sandbox_reexec "$0" "$@"

here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
repo=$(cd "$here/../.." && pwd)
secs=${1:-8}
target=${CARGO_TARGET_DIR:-$repo/target}
bin=${SPECTRA_BIN:-$target/debug/spectra}
fake=${FAKE_RADIOS:-$target/debug/examples/fake-radios}
power=${FAKE_POWER:-$target/debug/examples/fake-power}
for b in "$bin" "$fake" "$power"; do
    [ -x "$b" ] || {
        echo "router-load: missing $b (cargo build; cargo build -p spectra-radios --example fake-radios; -p spectra-power --example fake-power)" >&2
        exit 2
    }
done
rt=$(mktemp -d)
fail=0

# The probe sends the groups' commands in this order.
groups=(network audio power brightness bluetooth workspaces tray modes shell qml)
. "$here/setup.sh"
. "$here/checks.sh"
for g in "${groups[@]}"; do
    # shellcheck source=/dev/null
    . "$here/probes/$g.sh"
done
. "$here/probe.sh"

WAYLAND_DISPLAY=$sock QT_QUICK_BACKEND=software SPECTRA_LOCK_PREVIEW=1 SPECTRA_NODES=$repo/nodes:$rt/nodes \
    HYPRLAND_INSTANCE_SIGNATURE=$sig "$bin" shell --qs "$rt/qs" --shell-dir "$repo/shell" \
    >"$rt/shell.log" 2>&1 &
sleep "$secs"
"$bin" settings wifi
sleep 2

"$bin" graph || fail=1
g=$("$bin" graph --json 2>/dev/null || echo '{}')
log=$(sed 's/\x1b\[[0-9;]*m//g' "$rt/shell.log")
for group in "${groups[@]}"; do
    "check_$group"
done
if [ "$fail" = 0 ]; then echo "router-load: ok"; else
    echo "--- shell.log" >&2
    grep -iv "GlobalShortcut|global_shortcuts|Socket error|vault:" "$rt/shell.log" | head -60 >&2
fi
exit "$fail"
