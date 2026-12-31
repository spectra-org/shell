#!/usr/bin/env bash
# The bar's Wi-Fi popout and the Wi-Fi settings page with a real pointer and
# keyboard: `spectra shell` on a real Hyprland nested in a headless labwc
# (tools/demo/stage.sh: inside tools/sandbox and a device jail), a fake
# NetworkManager (fake-radios) on a private system bus, a virtual pointer
# (tools/demo/pointer.py) and wtype on the nested Hyprland only. Opens the
# popout by hover and by click, picks the secured Neighbour-5G, types a
# password without clicking the field and presses Enter; fails unless the
# popout stayed open and NetworkManager got exactly the typed password (the
# field had the keyboard). The same on Settings › Wi-Fi. Screenshots and logs
# land in the out dir.
#   nix develop -c tools/wifi-live-test/run.sh [out dir under /tmp/claude-$UID]
# WIFI_SHELL_DIR: another shell tree (default this one's shell/).
# WIFI_STRESS=<rounds>: instead, picks the row that many times with varied
# timing (scenario.sh, stress).
# Needs: a built spectra and fake-radios (SPECTRA_BIN / FAKE_RADIOS, else
# $CARGO_TARGET_DIR/debug/…), Hyprland 0.57+ (WIFI_HYPRLAND, else on PATH),
# labwc, wlr-randr, wtype, grim, python3 with pywayland and the
# wlr-virtual-pointer XML (DEMO_VPTR_XML, else on XDG_DATA_DIRS); the
# script fetches the missing tools from the flake's nixpkgs before the sandbox.
# Needs a render node (the nested Hyprland's Wayland backend) and user
# namespaces, so it is no flake check: run it after touching the bar popout,
# its focus grab or the Wi-Fi cards. The seat gets a waiting wtype for the
# whole run: without a keyboard Hyprland sends no keyboard enter, and a short
# wtype's first keys are lost before the client has its keymap.
set -Eeuo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
repo=$(cd "$here/../.." && pwd)
if [ "${SPECTRA_SANDBOX:-}" != 1 ]; then
    WIFI_HYPRLAND=${WIFI_HYPRLAND:-$(command -v Hyprland || true)}
    [ -n "$WIFI_HYPRLAND" ] && WIFI_HYPRLAND=$(readlink -f "$WIFI_HYPRLAND")
    export WIFI_HYPRLAND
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
# The nested Hyprland's Wayland backend needs a render node (dmabuf).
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
hypr=${WIFI_HYPRLAND:-}
for b in "$bin" "$fake" "$hypr"; do
    [ -x "$b" ] || {
        echo "wifi-live: missing ${b:-Hyprland} (cargo build; cargo build -p spectra-radios --example fake-radios)" >&2
        exit 2
    }
done
PATH=$(dirname "$bin"):$PATH
export PATH LANG=C.UTF-8 LC_ALL=C.UTF-8 SPECTRA_FONT_DIR=$repo/shell/assets/fonts

fail=0
bad() {
    echo "wifi-live: FAIL $*" >&2
    fail=1
}
logs() {
    cp "$rt"/*.log "$out/" 2>/dev/null || true
    cp "$rt"/hypr/*/hyprland.log "$out/" 2>/dev/null || true
}
trap 'echo "wifi-live: failed: $BASH_COMMAND" >&2; logs' ERR

# The fake NetworkManager on a private system bus (no service activation).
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
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$rt/system_bus
psk=sentinel-psk-4711
FAKE_RADIOS_EXPECT_PSK=$psk "$fake" >"$rt/fake.log" 2>&1 &

host_up "$rt" "$node"
cat >"$rt/hyprland.lua" <<'EOF'
hl.monitor({ output = "WAYLAND-1", mode = "1920x1080", position = "0x0", scale = "1" })
hl.config({
    xwayland = { enabled = false },
    ecosystem = { no_update_news = true, no_donation_nag = true },
    misc = { disable_hyprland_logo = true, disable_splash_rendering = true, force_default_wallpaper = 0 },
    animations = { enabled = false },
    cursor = { no_hardware_cursors = 1 },
})
hl.layer_rule({ match = { namespace = "spectra-bar-popout" }, no_anim = true })
EOF
hypr_up "$rt" "$hypr" "$rt/hyprland.lua"
export WAYLAND_DISPLAY=$HYPR_WL HYPRLAND_INSTANCE_SIGNATURE=$HYPR_SIG
hc() { hyprctl -i "$HYPR_SIG" "$@"; }

printf '\n[bar]\nentries = ["status", "spacer"]\n\n[welcome]\nenable = false\n' >>"$SPECTRA_CONFIG"
QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software SPECTRA_LOCK_PREVIEW=1 SPECTRA_NODES=$repo/nodes \
    "$bin" shell --shell-dir "${WIFI_SHELL_DIR:-$repo/shell}" >"$rt/shell.log" 2>&1 &
for _ in $(seq 150); do
    hc layers -j 2>/dev/null | grep -q '"spectra-bar"' && break
    sleep 0.2
done
sleep 3
. "$repo/tools/demo/pointer.sh"
pointer_up "$rt"
# A keyboard on the seat for the whole run (it only waits): without one
# Hyprland sends no keyboard enter, and a short wtype's first keys are lost.
wtype -s 3600000 -k Shift_L >/dev/null 2>&1 &
sleep 0.5
shot() { grim "$out/$1.png"; }

# The scenario's coordinates assume the bar on the left edge.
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
    echo "wifi-live: the bar is at $bx,$by, not on the left edge" >&2
    exit 1
}
# WIFI_LOAD=<n>: n busy loops beside the shell, so its frames come late.
for _ in $(seq "${WIFI_LOAD:-0}"); do
    while :; do :; done &
done
. "$here/scenario.sh"
if [ -n "${WIFI_STRESS:-}" ]; then stress "$WIFI_STRESS"; else scenario; fi

logs
if [ "$fail" = 0 ]; then echo "wifi-live: ok ($out)"; else echo "wifi-live: logs and shots in $out" >&2; fi
exit "$fail"
