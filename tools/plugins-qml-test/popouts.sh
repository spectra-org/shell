#!/usr/bin/env bash
# Plugins in the bar (184): the whole shell on a headless sway (tools/sandbox,
# a fake Hyprland) with each combination placed, driven by sway's virtual
# pointer. A look alone: its popout through `plugin.openPopout()`
# (popout-plugin/); an interval program (a [[bar.custom]] placed as
# plugin:cm): its menu by a click and a pick of its row; a running
# program: its menu by a click and a pick that changes its text; a program
# with a look (both-plugin/): the look shows the program's data and a click
# sends the program a message, whose answer the look shows.
# Screenshots of each step go to the output dir: look at them.
#   nix develop -c tools/plugins-qml-test/popouts.sh <outdir>   (a built
#   spectra: SPECTRA_BIN, else $CARGO_TARGET_DIR/debug/spectra, else target/debug/spectra)
set -euo pipefail
. "$(dirname "$(readlink -f "$0")")/../lib/sandbox.sh"
sandbox_reexec "$0" "$@"

here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
repo=$(cd "$here/../.." && pwd)
out=${1:?usage: popouts.sh <outdir>}
mkdir -p "$out"
bin=${SPECTRA_BIN:-${CARGO_TARGET_DIR:-$repo/target}/debug/spectra}
[ -x "$bin" ] || {
    echo "plugins-popouts: no daemon at $bin" >&2
    exit 2
}
rt=$(mktemp -d)
# The logs beside the screenshots, also after a failure.
trap 'cp "$rt"/*.log "$out"/ 2>/dev/null || true' EXIT
. "$here/lib.sh"
start_sway "$rt" || exit 1
sig=pp-fake
start_fake_hyprland "$rt" "$sig"

cfg=$rt/config.toml
cp "$SPECTRA_CONFIG" "$cfg"
cat >>"$cfg" <<TOML
[welcome]
enable = false
[bar]
entries = ["plugin:pop", "plugin:cm", "plugin:pp", "plugin:both", "spacer", "clock"]
[[bar.custom]]
name = "cm"
exec = "echo cm"
menu = "echo 'menu ran' >&2; echo '{\"label\":\"Pick me\",\"exec\":\"echo picked >&2\"}'"
[plugins.pop]
src = "$here/popout-plugin"
[plugins.pp]
exec = "$here/menu-plugin.sh"
[plugins.both]
src = "$here/both-plugin"
TOML

WAYLAND_DISPLAY=$sock QT_QUICK_BACKEND=software SPECTRA_LOCK_PREVIEW=1 SPECTRA_CONFIG=$cfg \
    HYPRLAND_INSTANCE_SIGNATURE=$sig "$bin" shell --qs "$(command -v qs)" --shell-dir "$repo/shell" \
    >"$rt/shell.log" 2>&1 &

logs=$XDG_STATE_HOME/spectra/plugins
fail=0
shot() { WAYLAND_DISPLAY=$sock grim "$out/$1.png"; }
# One virtual pointer for the run (pointer.py), fed through a fifo.
mkfifo "$rt/pointer"
WAYLAND_DISPLAY=$sock python3 "$here/pointer.py" "$rt" <"$rt/pointer" >"$rt/pointer.log" 2>&1 &
exec 3>"$rt/pointer"
click() { # x y
    echo "move $1 $2" >&3
    sleep 0.3
    echo click >&3
    sleep 0.2
}
seen() { grep -qF "$2" "$1" 2>/dev/null; }
wait_for() { # what, file, text: up to 15 s
    for _ in $(seq 150); do
        seen "$2" "$3" && {
            echo "ok:   $1"
            return 0
        }
        sleep 0.1
    done
    echo "FAIL: $1 ($2 lacks \"$3\")" >&2
    fail=1
}

wait_for "the look's popout loaded" "$logs/pop.log" "popout shown on HEADLESS-1"
wait_for "the program's data reached its look" "$logs/both.log" 'data {"label":"d0"}'
sleep 1
shot 1-look-popout

# The entries from the top of the 48 px bar: pop (the look) at 18,
# cm at 68, pp at 138, both at BOTH_Y; a popout's first row at y 82.
click 24 68
wait_for "a click on the interval program opens its menu" "$logs/cm.log" "menu ran"
sleep 1
shot 2-interval-menu
click 127 82
wait_for "picking its row runs the row's exec" "$logs/cm.log" "picked"

click 24 138
wait_for "a click on the running program opens its popout" "$logs/pp.log" "opened"
sleep 1
shot 3-running-menu
click 127 152
wait_for "picking its row reaches the program" "$logs/pp.log" "picked"
sleep 1
shot 4-running-picked

# Away from the open popout first: a click outside closes it.
click 1000 600
click 24 "${BOTH_Y:-188}"
wait_for "a click on the look sends its program a message" "$logs/both.log" 'got {"type":"message","data":{"click":"left"}}'
wait_for "the program's answer reached the look" "$logs/both.log" 'data {"label":"d1"}'
sleep 1
shot 5-both-answered
exit $fail
