#!/usr/bin/env bash
# Which workspaces each monitor's bar shows, nested as hyprsplit.sh: two
# outputs, windows on workspaces of both, the bar's model per monitor
# (bar-windows.qml, its BARSLOTS lines) against what each should show.
# Plain Hyprland: 1-3 on WAYLAND-1, 4-5 on PROBE-1, each bar only its own.
# With hyprsplit's init.lua: 1-3 and 11-12, each bar its own block.
# Never the session's Hyprland.
#   tools/displays-test/bar-monitors.sh <out dir under /tmp/claude-$UID> [hyprsplit init.lua]
# Needs labwc, wlr-randr, foot, jq, qs and Hyprland 0.57 (DISPLAYS_HYPRLAND) on PATH.
# Prints PASS/FAIL per step to <out>/bar-monitors.txt.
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
out=$1
init=${2:-}
rt=$XDG_RUNTIME_DIR
PATH=$(dirname "$hypr"):$PATH
mkdir -p "$out" "$rt/conf/hyprsplit"
split=
if [ -n "$init" ]; then
    cp "$init" "$rt/conf/hyprsplit/init.lua"
    split='hs = require("hyprsplit")
hs.config({ num_workspaces = 10, persistent_workspaces = false })'
fi
cat >"$rt/conf/hyprland.lua" <<EOF
package.path = "$rt/conf/?.lua;$rt/conf/?/init.lua;" .. package.path
$split
hl.monitor({ output = "WAYLAND-1", mode = "1280x720", position = "0x0", scale = 1 })
hl.config({
    xwayland = { enabled = false },
    ecosystem = { no_update_news = true, no_donation_nag = true },
    misc = { disable_hyprland_logo = true, disable_splash_rendering = true },
})
EOF
host_up "$rt" "$node"
hypr_up "$rt" "$hypr" "$rt/conf/hyprland.lua"
export WAYLAND_DISPLAY=$HYPR_WL HYPRLAND_INSTANCE_SIGNATURE=$HYPR_SIG
H() { hyprctl -i "$HYPR_SIG" "$@"; }
log=$out/bar-monitors.txt
: >"$log"
check() { # check <what> <want> <got>
    if [ "$2" = "$3" ]; then echo "PASS $1 ($3)" >>"$log"; else echo "FAIL $1: want '$2', got '$3'" >>"$log"; fi
}
slots() { { grep 'BARSLOTS' "$rt/bar.log" || true; } | tail -n1 | sed 's/.*BARSLOTS *//'; }
check_slots() { # check_slots <step> <want>: the bars settle on it within 3 s
    local got
    for _ in $(seq 30); do
        got=$(slots)
        [ "$2" = "$got" ] && break
        sleep 0.1
    done
    check "$1" "$2" "$got"
    H -j workspaces | jq -c '[.[] | {id, monitor}] | sort_by(.id)' >>"$log"
}
open() { # open <workspace> <monitor>
    local n
    n=$(H -j clients | jq length)
    H dispatch "hl.dsp.focus({ monitor = \"$2\" })" >/dev/null
    sleep 0.3
    H dispatch "hl.dsp.focus({ workspace = \"$1\" })" >/dev/null
    foot -a "w$1" >/dev/null 2>&1 &
    for _ in $(seq 50); do
        [ "$(H -j clients | jq length)" -gt "$n" ] && break
        sleep 0.1
    done
}

mkdir -p "$rt/barprobe"
cp -r "$repo/shell/modules/bar" "$rt/barprobe/bar"
cp "$here/bar-windows.qml" "$rt/barprobe/shell.qml"
qs -p "$rt/barprobe/shell.qml" >"$rt/bar.log" 2>&1 &
H output create headless PROBE-1 >/dev/null
H eval 'hl.monitor({ output = "PROBE-1", mode = "1280x720", position = "1280x0", scale = 1 })' >/dev/null
sleep 1
if [ -z "$init" ]; then
    # PROBE-1 first: it starts on the first free id (2), left when it shows 4.
    for w in 4 5; do open "$w" PROBE-1; done
    for w in 1 2 3; do open "$w" WAYLAND-1; done
    check "0 plain: Hyprland put 1-3 on WAYLAND-1, 4-5 on PROBE-1" "1,2,3 4,5" "$(H -j workspaces | jq -r '[.[] | select(.monitor == "WAYLAND-1") | .id] | sort | join(",")') $(H -j workspaces | jq -r '[.[] | select(.monitor == "PROBE-1") | .id] | sort | join(",")')"
    check_slots "1 plain: each bar shows its monitor's workspaces" "PROBE-1=4,5 WAYLAND-1=1,2,3"
    H output remove PROBE-1 >/dev/null
    check_slots "2 plain: PROBE-1 gone, its workspaces on WAYLAND-1" "WAYLAND-1=1,2,3,4,5"
else
    for w in 1 2 3; do open "$w" WAYLAND-1; done
    for w in 11 12; do open "$w" PROBE-1; done
    check_slots "1 hyprsplit: each bar shows its block" "PROBE-1=11,12,13,14,15 WAYLAND-1=1,2,3,4,5"
fi
{
    echo "== bar log"
    grep -v 'BARWS\|BARSLOTS' "$rt/bar.log" | head -n 40 || true
} >>"$log"
echo "bar-monitors: $log"
