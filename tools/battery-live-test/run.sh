#!/usr/bin/env bash
# The power node (197) in a real shell: `spectra shell` on a real Hyprland
# nested in a headless labwc (tools/demo/stage.sh: inside tools/sandbox and a
# device jail), a private system bus with fake-power (fake UPower and
# power-profiles-daemon) and fake-radios (fake NetworkManager, BlueZ and
# logind), and a virtual pointer (tools/demo/pointer.py) on the nested
# Hyprland only. Checks the bar's battery item (indicator@1) through
# discharging, charging and critical, its popout (hover, pinned) with the
# profile switch, the low and critical notices, the lock's battery card and
# `spectra graph`. No power action is ever sent; the real system bus,
# UPower and logind are not reached. Screenshots and logs land in the out dir.
#   nix develop -c tools/battery-live-test/run.sh [out dir under /tmp/claude-$UID]
# BATTERY_SHELL_DIR: another shell tree (default this one's shell/).
# Needs what tools/wifi-live-test needs. No flake check (a render node, user
# namespaces): run it after touching nodes/power, crates/power's node or the
# bar's indicators.
set -Eeuo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
repo=$(cd "$here/../.." && pwd)
if [ "${SPECTRA_SANDBOX:-}" != 1 ]; then
    BATTERY_HYPRLAND=${BATTERY_HYPRLAND:-$(command -v Hyprland || true)}
    [ -n "$BATTERY_HYPRLAND" ] && BATTERY_HYPRLAND=$(readlink -f "$BATTERY_HYPRLAND")
    export BATTERY_HYPRLAND
    # The tools the sandbox's PATH may lack, from the flake's nixpkgs.
    missing=()
    for t in labwc wlr-randr wtype grim; do command -v "$t" >/dev/null || missing+=("nixpkgs#$t"); done
    [ -n "${DEMO_VPTR_XML:-}" ] || missing+=("nixpkgs#wlr-protocols")
    if [ ${#missing[@]} -gt 0 ]; then
        for p in $(nix build --no-link --print-out-paths --inputs-from "$repo" "${missing[@]}"); do
            [ -d "$p/bin" ] && PATH=$p/bin:$PATH
            [ -f "$p/share/wlr-protocols/unstable/wlr-virtual-pointer-unstable-v1.xml" ] &&
                export DEMO_VPTR_XML=$p/share/wlr-protocols/unstable/wlr-virtual-pointer-unstable-v1.xml
        done
        export PATH
    fi
fi
. "$repo/tools/lib/sandbox.sh"
sandbox_reexec "$0" "$@"
args=("$@")
out=${1:-$(mktemp -d)}
. "$repo/tools/demo/stage.sh"
node=
for n in /dev/dri/renderD*; do
    [ -e "$n" ] && node=$n && break
done
jail_reexec "$node" "$(readlink -f "$0")" "${args[@]}"
mkdir -p "$out"
rt=$XDG_RUNTIME_DIR
target=${CARGO_TARGET_DIR:-$repo/target}
bin=${SPECTRA_BIN:-$target/debug/spectra}
fake=${FAKE_RADIOS:-$target/debug/examples/fake-radios}
power=${FAKE_POWER:-$target/debug/examples/fake-power}
hypr=${BATTERY_HYPRLAND:-}
for b in "$bin" "$fake" "$power" "$hypr"; do
    [ -x "$b" ] || {
        echo "battery-live: missing ${b:-Hyprland} (cargo build; cargo build -p spectra-radios --example fake-radios; -p spectra-power --example fake-power)" >&2
        exit 2
    }
done
PATH=$(dirname "$bin"):$PATH
export PATH LANG=C.UTF-8 LC_ALL=C.UTF-8 SPECTRA_FONT_DIR=$repo/shell/assets/fonts

fail=0
bad() {
    echo "battery-live: FAIL $*" >&2
    fail=1
}
ok() { echo "battery-live: ok $*"; }
logs() {
    cp "$rt"/*.log "$out/" 2>/dev/null || true
    cp "$rt"/hypr/*/hyprland.log "$out/" 2>/dev/null || true
}
trap 'echo "battery-live: failed: $BASH_COMMAND" >&2; logs' ERR

# The fakes on a private system bus (no service activation).
cat >"$rt/system.conf" <<XML
<busconfig>
  <type>system</type>
  <listen>unix:path=$rt/system_bus</listen>
  <auth>EXTERNAL</auth>
  <policy context="default">
    <allow send_destination="*" eavesdrop="true"/>
    <allow eavesdrop="true"/>
    <allow own="*"/>
  </policy>
</busconfig>
XML
dbus-daemon --config-file="$rt/system.conf" --nofork --nopidfile >"$rt/bus.log" 2>&1 &
for _ in $(seq 50); do
    [ -S "$rt/system_bus" ] && break
    sleep 0.1
done
# Never the real system bus: the daemon reads this address for everything.
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$rt/system_bus
[ -S "$rt/system_bus" ] || {
    echo "battery-live: no private system bus; refusing to go on" >&2
    exit 1
}
"$fake" >"$rt/fake.log" 2>&1 &
# "<percent> <UPower state>": 1 charging, 2 discharging.
echo "64 2" >"$rt/battery"
"$power" --percent 64 --control "$rt/battery" >"$rt/power.log" 2>&1 &

host_up "$rt" "$node"
cat >"$rt/hyprland.lua" <<'LUA'
hl.monitor({ output = "WAYLAND-1", mode = "1920x1080", position = "0x0", scale = "1" })
hl.config({
    xwayland = { enabled = false },
    ecosystem = { no_update_news = true, no_donation_nag = true },
    misc = { disable_hyprland_logo = true, disable_splash_rendering = true, force_default_wallpaper = 0 },
    animations = { enabled = false },
    cursor = { no_hardware_cursors = 1 },
})
hl.layer_rule({ match = { namespace = "spectra-bar-popout" }, no_anim = true })
LUA
hypr_up "$rt" "$hypr" "$rt/hyprland.lua"
export WAYLAND_DISPLAY=$HYPR_WL HYPRLAND_INSTANCE_SIGNATURE=$HYPR_SIG
hc() { hyprctl -i "$HYPR_SIG" "$@"; }

# The sandbox's config turns notifications off; the notices are checked here.
sed -i '/^\[notifications\]$/{n;s/enable = false/enable = true/}; s/^fingerprint = "off"$/&\nentries = ["clock", "date", "password", "battery"]/' "$SPECTRA_CONFIG"
printf '\n[bar]\nentries = ["battery", "status", "spacer"]\n\n[welcome]\nenable = false\n' >>"$SPECTRA_CONFIG"
QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software SPECTRA_LOCK_PREVIEW=1 SPECTRA_NODES=$repo/nodes \
    "$bin" shell --shell-dir "${BATTERY_SHELL_DIR:-$repo/shell}" >"$rt/shell.log" 2>&1 &
for _ in $(seq 150); do
    hc layers -j 2>/dev/null | grep -q '"spectra-bar"' && break
    sleep 0.2
done
sleep 3
. "$repo/tools/demo/pointer.sh"
pointer_up "$rt"
wtype -s 3600000 -k Shift_L >/dev/null 2>&1 &
sleep 0.5
shot() { grim "$out/$1.png"; }

bar=$(hc layers -j | python3 -c '
import json, sys
for mon in json.load(sys.stdin).values():
    for lvl in mon["levels"].values():
        for l in lvl:
            if l["namespace"] == "spectra-bar":
                print(l["x"], l["y"], l["w"], l["h"])
')
read -r bx by _ _ <<<"$bar"
[ "$bx,$by" = 0,0 ] || {
    echo "battery-live: the bar is at $bx,$by, not on the left edge" >&2
    exit 1
}
. "$here/scenario.sh"
scenario

logs
if [ "$fail" = 0 ]; then echo "battery-live: ok ($out)"; else echo "battery-live: logs and shots in $out" >&2; fi
exit "$fail"
