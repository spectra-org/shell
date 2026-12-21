#!/usr/bin/env bash
# The bar's `[bar.workspaces] only = "active"` per monitor, nested as
# bar-monitors.sh: two outputs, windows opened, workspaces switched,
# windows moved and closed; each bar's active workspace, its window count,
# the focused one and the "+N" past max_windows = 2 (bar-active.qml, its
# BARACTIVE lines) against what each should show. Plain Hyprland: 1 and 2
# on WAYLAND-1, 4 on PROBE-1. With hyprsplit's init.lua: 1-2 and 11.
# Never the session's Hyprland.
#   tools/displays-test/bar-active.sh <out dir under /tmp/claude-$UID> [hyprsplit init.lua]
# Needs labwc, wlr-randr, foot, jq, qs and Hyprland 0.57 (DISPLAYS_HYPRLAND) on PATH.
# Prints PASS/FAIL per step to <out>/bar-active.txt.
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
cat >"$rt/conf/hyprland.lua" <<LUA
package.path = "$rt/conf/?.lua;$rt/conf/?/init.lua;" .. package.path
$split
hl.monitor({ output = "WAYLAND-1", mode = "1280x720", position = "0x0", scale = 1 })
hl.config({
    xwayland = { enabled = false },
    ecosystem = { no_update_news = true, no_donation_nag = true },
    misc = { disable_hyprland_logo = true, disable_splash_rendering = true },
})
LUA
host_up "$rt" "$node"
hypr_up "$rt" "$hypr" "$rt/conf/hyprland.lua"
export WAYLAND_DISPLAY=$HYPR_WL HYPRLAND_INSTANCE_SIGNATURE=$HYPR_SIG
H() { hyprctl -i "$HYPR_SIG" "$@"; }
log=$out/bar-active.txt
: >"$log"
check() { # check <what> <want> <got>
    if [ "$2" = "$3" ]; then echo "PASS $1 ($3)" >>"$log"; else echo "FAIL $1: want '$2', got '$3'" >>"$log"; fi
}
shown() { { grep 'BARACTIVE' "$rt/bar.log" || true; } | tail -n1 | sed 's/.*BARACTIVE *//'; }
check_bar() { # check_bar <step> <want>: the bars settle on it within 3 s
    local got
    for _ in $(seq 30); do
        got=$(shown)
        [ "$2" = "$got" ] && break
        sleep 0.1
    done
    check "$1" "$2" "$got"
}
focus_ws() { # focus_ws <workspace> <monitor>
    H dispatch "hl.dsp.focus({ monitor = \"$2\" })" >/dev/null
    sleep 0.3
    H dispatch "hl.dsp.focus({ workspace = \"$1\" })" >/dev/null
    sleep 0.3
}
pids=()
open() { # open <workspace> <monitor> <app id>
    local n
    n=$(H -j clients | jq length)
    focus_ws "$1" "$2"
    foot -a "$3" >/dev/null 2>&1 &
    pids+=($!)
    for _ in $(seq 50); do
        [ "$(H -j clients | jq length)" -gt "$n" ] && break
        sleep 0.1
    done
    sleep 0.3
}
addr() { H -j clients | jq -r --arg c "$1" '.[] | select(.class == $c) | .address'; }
mv() { H dispatch "hl.dsp.window.move({ workspace = \"$2\", window = \"address:$(addr "$1")\", follow = false })" >/dev/null; }

mkdir -p "$rt/barprobe"
cp -r "$repo/shell/modules/bar" "$rt/barprobe/bar"
cp "$here/bar-active.qml" "$rt/barprobe/shell.qml"
qs -p "$rt/barprobe/shell.qml" >"$rt/bar.log" 2>&1 &
H output create headless PROBE-1 >/dev/null
H eval 'hl.monitor({ output = "PROBE-1", mode = "1280x720", position = "1280x0", scale = 1 })' >/dev/null
sleep 1
if [ -z "$init" ]; then a=1 b=2 c=4; else a=1 b=2 c=11; fi
open "$c" PROBE-1 pa
open "$a" WAYLAND-1 wa
open "$a" WAYLAND-1 wb
check_bar "1 each bar its active workspace, focus on WAYLAND-1's second window" "PROBE-1=$c/1/-1/0 WAYLAND-1=$a/2/1/0"
focus_ws "$b" WAYLAND-1
check_bar "2 WAYLAND-1 to an empty workspace" "PROBE-1=$c/1/-1/0 WAYLAND-1=$b/0/-1/0"
focus_ws "$a" WAYLAND-1
H dispatch 'hl.dsp.focus({ window = "address:'"$(addr wb)"'" })' >/dev/null
check_bar "3 back, its windows again" "PROBE-1=$c/1/-1/0 WAYLAND-1=$a/2/1/0"
focus_ws "$c" PROBE-1
check_bar "4 focus to PROBE-1's window" "PROBE-1=$c/1/0/0 WAYLAND-1=$a/2/-1/0"
mv wb "$c"
check_bar "5 a window moved to PROBE-1's workspace" "PROBE-1=$c/2/0/0 WAYLAND-1=$a/1/-1/0"
open "$a" WAYLAND-1 wc
open "$a" WAYLAND-1 wd
check_bar "6 three on WAYLAND-1, cap 2: the focused third kept, +1" "PROBE-1=$c/2/-1/0 WAYLAND-1=$a/2/1/1"
kill "${pids[4]}"
check_bar "7 the focused window closed, focus to the one left" "PROBE-1=$c/2/-1/0 WAYLAND-1=$a/2/1/0"
{
    echo "== bar log"
    grep -v 'BARACTIVE' "$rt/bar.log" | head -n 40 || true
    echo "== bar lines"
    grep 'BARACTIVE' "$rt/bar.log" || true
} >>"$log"
echo "bar-active: $log"
