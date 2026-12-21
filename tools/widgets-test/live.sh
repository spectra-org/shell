#!/usr/bin/env bash
# Desktop widgets in a real Hyprland nested in a headless labwc (tools/sandbox,
# the demo's device jail): probe.qml's four DesktopWidget windows, a floating
# foot dragged over them in steps (with pauses), then the expanding card
# clicked, a window focused and clicked beside it. Never the session's
# Hyprland. Writes the probe's log (T lines) and PASS/FAIL lines to <out>.
#   tools/widgets-test/live.sh <out dir under /tmp/claude-$UID> [busy ms]
# busy ms: the probe blocks its GUI thread that long after the card expands.
# Needs labwc, wlr-randr, foot, wlrctl, wtype, jq and qs on PATH.
set -Eeuo pipefail
here=$(dirname "$(readlink -f "$0")")
repo=$(readlink -f "$here/../..")
. "$repo/tools/lib/sandbox.sh"
sandbox_reexec "$0" "$@"
. "$repo/tools/demo/stage.sh"
hypr=${WIDGETS_HYPRLAND:-$(readlink -f "$(command -v Hyprland)")}
node=
for n in /dev/dri/renderD*; do [ -e "$n" ] && node=$n && break; done
jail_reexec "$node" "$(readlink -f "$0")" "$@"
out=$1
export PROBE_BUSY_MS=${2:-0}
rt=$XDG_RUNTIME_DIR
PATH=$(dirname "$hypr"):$PATH
mkdir -p "$out"
cat >"$rt/hyprland.lua" <<'EOF'
hl.monitor({ output = "WAYLAND-1", mode = "1920x1080", position = "0x0", scale = 1 })
hl.config({
    xwayland = { enabled = false },
    ecosystem = { no_update_news = true, no_donation_nag = true },
    misc = { disable_hyprland_logo = true, disable_splash_rendering = true },
    input = { follow_mouse = 1 },
    debug = { disable_logs = false },
})
EOF
host_up "$rt" "$node"
hypr_up "$rt" "$hypr" "$rt/hyprland.lua"
export WAYLAND_DISPLAY=$HYPR_WL HYPRLAND_INSTANCE_SIGNATURE=$HYPR_SIG
H() { hyprctl -i "$HYPR_SIG" "$@"; }
D() { H dispatch "$1" | grep -v "^ok$" >&2 || true; }
log=$out/result.txt
: >"$log"
check() { # check <what> <want> <got>
    if [ "$2" = "$3" ]; then echo "PASS $1 ($3)" >>"$log"; else echo "FAIL $1: want '$2', got '$3'" >>"$log"; fi
}

# The shell, links resolved, with the probe beside shell.qml.
cp -rL "$repo/shell" "$rt/cfg"
cp "$here/probe.qml" "$rt/cfg/probe.qml"
spot_of() { grep -o "W $1 spot=[a-z-]*" "$out/probe.log" | tail -1 | cut -d= -f2; }
# How often a card started sliding in (slide 1.00 then less).
slides() { grep -o "W $1 spot=[a-z-]* slide=[0-9.]*" "$out/probe.log" | awk -v p=0 '{ s = $NF; sub("slide=", "", s); s += 0; if (p && s < 1) n++; p = (s == 1) } END { print n + 0 }'; }
mark() { echo "T $(($(date +%s%3N) % 1000000)) MARK $*" >>"$out/marks.txt"; }
: >"$out/marks.txt"
QT_QPA_PLATFORM=wayland qs -p "$rt/cfg/probe.qml" >"$out/probe.log" 2>&1 &
sleep 4

foot >/dev/null 2>&1 &
for _ in $(seq 50); do
    [ "$(H -j clients | jq length)" -gt 0 ] && break
    sleep 0.1
done
sleep 0.5
D 'hl.dsp.window.float({ action = "set", window = "class:foot" })'
D 'hl.dsp.window.resize({ x = 700, y = 450, window = "class:foot" })'
D 'hl.dsp.window.move({ x = 600, y = 300, window = "class:foot" })'
sleep 3
H -j clients | jq -c '.[] | {at, size, floating}' >>"$log"

# A drag: 40 px steps every 40 ms, a 400 ms pause on the way (a hand
# that hesitates), over the top-right card, then down over the bottom-right
# one, then back to the middle.
drag() { # drag <x0> <y0> <x1> <y1>
    local i n=12
    for i in $(seq 1 $n); do
        D "hl.dsp.window.move({ x = $(($1 + ($3 - $1) * i / n)), y = $(($2 + ($4 - $2) * i / n)), window = \"class:foot\" })"
        sleep 0.04
    done
}
mark drag-start
drag 600 300 1000 60
sleep 0.4
drag 1000 60 1250 20
mark over-a
sleep 3
check "drag: a covered card moves to the free corner" "top-left" "$(spot_of a)"
mark drag-down
drag 1250 20 1250 600
sleep 0.4
drag 1250 600 1250 640
mark over-b
sleep 3
check "drag: a back home once free" "top-right" "$(spot_of a)"
check "drag: b covered, moves" "top-left" "$(spot_of b)"
mark drag-away
drag 1250 640 600 300
mark away
sleep 4
check "drag: b back home" "bottom-right" "$(spot_of b)"
check "drag: one slide out and in per move (a, b: two moves each)" "2 2" "$(slides a) $(slides b)"

# The expanding card (bottom-left, foot at 600,300 700x450). Each round
# starts with a click on the empty desktop (no window focused).
active() { H -j activewindow | jq -r '.class // "none"'; }
cal_state() { grep -o 'W cal .*' "$out/probe.log" | tail -1 | grep -o 'expanded=[a-z]*'; }
at() {
    D "hl.dsp.cursor.move({ x = $1, y = $2 })"
    sleep 0.3
}
click() {
    mark "click $*"
    wlrctl pointer click left
    sleep 1
}
blank() {
    at 1500 950
    click desk
}
# The nested seat has a keyboard only while a virtual one exists: one that
# types a "z" (nowhere: the card ignores it) after a minute keeps it.
wtype -s 60000 z &
keeper=$!
blank
at 150 950
click card
check "1 a click expands the card" "expanded=true" "$(cal_state)"
# Moving onto a window (follow_mouse = 1) gives it the keyboard: nothing of
# the card holds the pointer or keyboard outside it.
wlrctl pointer move 750 -450
sleep 1.5
check "1 hovering a window while expanded: the window gets the keyboard" "foot" "$(active)"
check "1 ... and the card collapses" "expanded=false" "$(cal_state)"
blank
at 150 950
click card
at 900 500
click window
check "2 a click on a window: the window is focused" "foot" "$(active)"
check "2 ... and the card collapsed" "expanded=false" "$(cal_state)"
blank
at 150 950
click card
at 1500 950
click desk
check "3 a click on the empty desktop collapses the card" "expanded=false" "$(cal_state)"
# The card's own keyboard: Esc collapses it.
at 150 950
click card
wtype -k Escape
sleep 1
check "4 Esc in the expanded card collapses it" "expanded=false" "$(cal_state)"
kill "$keeper" 2>/dev/null || true
cp "$rt/hypr"/*/hyprland.log "$out/" 2>/dev/null || true
echo "widgets: $log"
