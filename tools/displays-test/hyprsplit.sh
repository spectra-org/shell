#!/usr/bin/env bash
# The window rescue with hyprsplit (per-monitor workspaces), nested as
# live.sh: hyprsplit's init.lua loaded the way home-manager does
# (`require("hyprsplit")`, 10 per monitor), windows on the second output's
# workspaces 12 and 13; the output removed and made again. Never the
# session's Hyprland.
#   tools/displays-test/hyprsplit.sh <hyprsplit init.lua> <spectra bin dir> <out dir under /tmp/claude-$UID>
# init.lua: `nix build github:shezdy/hyprsplit#hyprsplitlua`, share/hyprsplit/init.lua.
# Needs labwc, wlr-randr, wlrctl, jq, foot and Hyprland 0.57 (DISPLAYS_HYPRLAND)
# on PATH. Prints PASS/FAIL per step to <out>/hyprsplit.txt.
set -Eeuo pipefail
here=$(dirname "$(readlink -f "$0")")
repo=$(readlink -f "$here/../..")
. "$repo/tools/lib/sandbox.sh"
sandbox_reexec "$0" "$@"
. "$repo/tools/demo/stage.sh"
hypr=${DISPLAYS_HYPRLAND:-$(readlink -f "$(command -v Hyprland)")}
node=
for n in /dev/dri/renderD*; do [ -e "$n" ] && node=$n && break; done
jail_reexec "$node" "$(readlink -f "$0")" "$@"
init=$1
bin=$(readlink -f "$2")
out=$3
rt=$XDG_RUNTIME_DIR
PATH=$bin:$(dirname "$hypr"):$PATH
mkdir -p "$out" "$rt/conf/hyprsplit"
cp "$init" "$rt/conf/hyprsplit/init.lua"
cat >"$rt/conf/hyprland.lua" <<EOF
package.path = "$rt/conf/?.lua;$rt/conf/?/init.lua;" .. package.path
hs = require("hyprsplit")
hs.config({ num_workspaces = 10, persistent_workspaces = false })
hl.monitor({ output = "WAYLAND-1", mode = "1280x720", position = "0x0", scale = 1 })
hl.config({
    xwayland = { enabled = false },
    ecosystem = { no_update_news = true, no_donation_nag = true },
    misc = { disable_hyprland_logo = true, disable_splash_rendering = true },
})
EOF
printf '%s\n' '[monitors]' 'main = "WAYLAND-1"' >>"$SPECTRA_CONFIG"
host_up "$rt" "$node"
hypr_up "$rt" "$hypr" "$rt/conf/hyprland.lua"
export WAYLAND_DISPLAY=$HYPR_WL HYPRLAND_INSTANCE_SIGNATURE=$HYPR_SIG
H() { hyprctl -i "$HYPR_SIG" "$@"; }
at() { H -j clients | jq -r --arg c "$1" '.[] | select(.class == $c) | "\(.workspace.id) \(.monitor)"'; }
log=$out/hyprsplit.txt
: >"$log"
check() { # check <what> <want> <got>
    if [ "$2" = "$3" ]; then echo "PASS $1 ($3)" >>"$log"; else echo "FAIL $1: want '$2', got '$3'" >>"$log"; fi
}
dump() {
    {
        echo "== $1"
        H -j monitors | jq -c '[.[] | {id, name, ws: .activeWorkspace.id}]'
        H -j workspaces | jq -c '[.[] | {id, monitor, windows}] | sort_by(.id)'
        H -j clients | jq -c '[.[] | {class, ws: .workspace.id, monitor}] | sort_by(.ws)'
    } >>"$log"
}
probe() {
    H output create headless PROBE-1 >/dev/null
    H eval 'hl.monitor({ output = "PROBE-1", mode = "1280x720", position = "1280x0", scale = 1 })' >/dev/null
}
open() { # open <class> <workspace> <monitor>
    H dispatch "hl.dsp.focus({ monitor = \"$3\" })" >/dev/null
    H dispatch "hl.dsp.focus({ workspace = \"$2\" })" >/dev/null
    foot -a "$1" >/dev/null 2>&1 &
    for _ in $(seq 50); do
        [ -n "$(at "$1")" ] && break
        sleep 0.1
    done
}

spectra daemon >"$rt/daemon.log" 2>&1 &
for _ in $(seq 100); do
    [ -S "$SPECTRA_SOCKET" ] && break
    sleep 0.1
done
probe
sleep 1.5
open one 12 PROBE-1
open two 13 PROBE-1
open three 4 WAYLAND-1
sleep 1
dump "1. one on 12, two on 13 (PROBE-1), three on 4 (WAYLAND-1)"
check "1 one on PROBE-1's 12" "12 1" "$(at one)"

H output remove PROBE-1 >/dev/null
sleep 2
dump "2. PROBE-1 removed"
check "2 one into slot 2 on WAYLAND-1" "2 0" "$(at one)"
check "2 two into slot 3" "3 0" "$(at two)"
check "2 three stays on 4" "4 0" "$(at three)"
check "2 WAYLAND-1 still shows 4" "4" "$(H -j monitors | jq -r '.[] | select(.name == "WAYLAND-1") | .activeWorkspace.id')"
check "2 nothing out of reach" "" "$(H -j clients | jq -r '.[] | select(.workspace.id > 10) | .class')"

probe
sleep 2.5
dump "3. PROBE-1 back"
check "3 one back on 12" "12 1" "$(at one)"
check "3 two back on 13" "13 1" "$(at two)"
check "3 three stays on 4" "4 0" "$(at three)"

H output remove PROBE-1 >/dev/null
sleep 2
addr=$(H -j clients | jq -r '.[] | select(.class == "one") | .address')
H dispatch "hl.dsp.window.move({ workspace = \"7\", window = \"address:$addr\", follow = false })" >/dev/null
sleep 1
probe
sleep 2.5
dump "4. removed again, one moved to 7 by hand, PROBE-1 back"
check "4 one stays where you put it" "7 0" "$(at one)"
check "4 two back on 13" "13 1" "$(at two)"
{
    echo "== daemon"
    grep -i "displays" "$rt/daemon.log" || true
} >>"$log"
echo "hyprsplit: $log"
