#!/usr/bin/env bash
# The window rescue with hyprsplit (per-monitor workspaces), nested as
# live.sh: hyprsplit's init.lua loaded the way home-manager does
# (`require("hyprsplit")`, 10 per monitor), windows on the second output's
# workspaces 12 and 13; the output removed and made again. Never the
# session's Hyprland.
#   tools/displays-test/hyprsplit.sh <hyprsplit init.lua> <spectra bin dir> <out dir under /tmp/claude-$UID>
# init.lua: `nix build github:shezdy/hyprsplit#hyprsplitlua`, share/hyprsplit/init.lua.
# Needs labwc, wlr-randr, wlrctl, jq, foot and Hyprland 0.57 (DISPLAYS_HYPRLAND)
# and qs on PATH. Prints PASS/FAIL per step to <out>/hyprsplit.txt; the
# "bar" checks compare the bar's workspace windows (bar-windows.qml) with
# Hyprland's.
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
truth() { H -j clients | jq -r '[.[] | select(.workspace.id > 0) | "\(.workspace.id):\(.address | ltrimstr("0x"))"] | sort | join(" ")'; }
bar() { { grep 'BARWS' "$rt/bar.log" || true; } | tail -n1 | sed 's/.*BARWS *//'; }
check_bar() { # check_bar <step>: the bar's model settles on Hyprland's within 3 s
    local want got
    for _ in $(seq 30); do
        want=$(truth) got=$(bar)
        [ "$want" = "$got" ] && break
        sleep 0.1
    done
    check "$1 bar shows each window on its workspace" "$want" "$got"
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

mkdir -p "$rt/barprobe"
cp -r "$repo/shell/modules/bar" "$rt/barprobe/bar"
cp "$here/bar-windows.qml" "$rt/barprobe/shell.qml"
qs -p "$rt/barprobe/shell.qml" >"$rt/bar.log" 2>&1 &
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
check_bar 1

H output remove PROBE-1 >/dev/null
sleep 2
dump "2. PROBE-1 removed"
check "2 one into slot 2 on WAYLAND-1" "2 0" "$(at one)"
check "2 two into slot 3" "3 0" "$(at two)"
check "2 three stays on 4" "4 0" "$(at three)"
check "2 WAYLAND-1 still shows 4" "4" "$(H -j monitors | jq -r '.[] | select(.name == "WAYLAND-1") | .activeWorkspace.id')"
check "2 nothing out of reach" "" "$(H -j clients | jq -r '.[] | select(.workspace.id > 10) | .class')"
check_bar 2

# Looking at slot 2 keeps workspace 2 alive when one leaves it, as on a
# desk in use (an emptied workspace that is not shown is destroyed, which
# would hide a window the bar wrongly kept there).
H dispatch 'hl.dsp.focus({ workspace = "2" })' >/dev/null
probe
sleep 2.5
dump "3. PROBE-1 back"
check "3 one back on 12" "12 1" "$(at one)"
check "3 two back on 13" "13 1" "$(at two)"
check "3 three stays on 4" "4 0" "$(at three)"
check_bar 3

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
check_bar 4

mv() { H dispatch "hl.dsp.window.move({ workspace = \"$2\", window = \"address:$(H -j clients | jq -r --arg c "$1" '.[] | select(.class == $c) | .address')\", follow = false })" >/dev/null; }
mv two 6
mv three 15
sleep 0.5
dump "5. two to 6 (WAYLAND-1), three to 15 (PROBE-1), silently"
check "5 two on 6" "6 0" "$(at two)"
check_bar 5

addr() { H -j clients | jq -r --arg c "$1" '.[] | select(.class == $c) | .address'; }
a2=$(addr two) a3=$(addr three)
for round in 1 2 3 4 5 6 7 8; do
    b=
    for w in 16 3 17 8 12 9 18; do b="$b dispatch hl.dsp.window.move({ workspace = \"$w\", window = \"address:$a2\", follow = false }) ;"; done
    for w in 2 14 5; do b="$b dispatch hl.dsp.window.move({ workspace = \"$w\", window = \"address:$a3\", follow = false }) ;"; done
    H --batch "$b" >/dev/null
    sleep 0.0$round
done
sleep 0.5
dump "6. bursts of moves across both monitors (one hyprctl --batch each)"
check "6 two on 18" "18" "$(at two | cut -d" " -f1)"
check_bar 6

H output remove PROBE-1 >/dev/null
sleep 2
probe
sleep 2.5
dump "7. PROBE-1 removed and back once more"
check_bar 7
{
    echo "== bar log"
    grep -v BARWS "$rt/bar.log" | head -n 40 || true
} >>"$log"
{
    echo "== daemon"
    grep -i "displays" "$rt/daemon.log" || true
} >>"$log"
echo "hyprsplit: $log"
