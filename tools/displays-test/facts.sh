#!/usr/bin/env bash
# Prints what Hyprland does with monitor rules and unplugged outputs (182):
# a real Hyprland nested in a headless labwc, inside tools/sandbox and the
# demo's device jail (tools/demo/stage.sh); its second output is a headless
# one made and removed with `hyprctl output`. Never the session's Hyprland.
#   tools/displays-test/facts.sh <out dir under /tmp/claude-$UID>
# Needs labwc, wlr-randr, jq, foot and Hyprland 0.57 (DISPLAYS_HYPRLAND,
# else the one on PATH) on PATH.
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
rt=$XDG_RUNTIME_DIR
PATH=$(dirname "$hypr"):$PATH
state=$XDG_STATE_HOME/spectra
mkdir -p "$state" "$out"

cat >"$rt/hyprland.lua" <<EOF
hl.monitor({ output = "WAYLAND-1", mode = "1280x720", position = "0x0", scale = 1 })
hl.monitor({ output = "PROBE-1", mode = "1280x720", position = "1280x0", scale = 1 })
hl.config({
    xwayland = { enabled = false },
    ecosystem = { no_update_news = true, no_donation_nag = true },
    misc = { disable_hyprland_logo = true, disable_splash_rendering = true },
})
pcall(dofile, "$state/displays.lua")
EOF
# Spectra's file: PROBE-1 at scale 2, by description when Hyprland gives one.
printf 'hl.monitor({ output = "PROBE-1", mode = "1280x720", position = "1280x0", scale = 2 })\n' >"$state/displays.lua"

host_up "$rt" "$node"
hypr_up "$rt" "$hypr" "$rt/hyprland.lua"
export WAYLAND_DISPLAY=$HYPR_WL
H() { hyprctl -i "$HYPR_SIG" "$@"; }
mons() {
    echo "== $1"
    H -j monitors all | jq -c '.[] | {name, description, make, model, serial, w: .width, h: .height, hz: .refreshRate, x, y, scale, transform, disabled, vrr, mirrorOf, ws: .activeWorkspace.id}'
}
wss() { H -j workspaces | jq -c '[.[] | {id, monitor, windows}]'; }
clients() { H -j clients | jq -c '[.[] | {class, ws: .workspace.id, monitor}]'; }

{
    echo "Hyprland: $("$hypr" --version | head -1)"
    H output create headless PROBE-1
    sleep 1
    mons "1. PROBE-1 made: config says scale 1, the dofile'd file scale 2"
    H -j monitors all | jq '.[] | select(.name == "PROBE-1") | .availableModes' | head -5

    H reload
    sleep 1
    mons "2. after hyprctl reload"

    H eval 'hl.monitor({ output = "PROBE-1", disabled = true })'
    sleep 1
    mons "3. eval partial { output, disabled = true }"
    H eval 'hl.monitor({ output = "PROBE-1", disabled = false })'
    sleep 1
    mons "4. eval partial { output, disabled = false }: scale and position kept?"

    H eval 'hl.monitor({ output = "PROBE-1", scale = 1.5 })'
    sleep 1
    mons "5. eval partial { output, scale = 1.5 }: mode and position kept?"
    H eval 'hl.monitor({ output = "PROBE-1", mode = "1280x720", position = "0x720", scale = 1, transform = 1 })'
    sleep 1
    mons "6. eval full rule, position 0x720, transform 1"
    H eval 'hl.monitor({ output = "PROBE-1", mode = "1280x720", position = "1280x0", scale = 1.33 })'
    sleep 1
    mons "7. eval scale 1.33 (does not divide 1280x720)"
    H configerrors

    H reload
    sleep 1
    mons "8. after reload: eval'd rules survive?"

    desc=$(H -j monitors all | jq -r '.[] | select(.name == "PROBE-1") | .description')
    printf 'hl.monitor({ output = "desc:%s", mode = "1280x720", position = "1280x0", scale = 1.25 })\n' "$desc" >"$state/displays.lua"
    H reload
    sleep 1
    mons "9. the file keyed by desc:$desc, scale 1.25, after reload"

    H eval 'hl.monitor({ output = "PROBE-1", mirror = "WAYLAND-1" })'
    sleep 1
    mons "10. eval partial { mirror = WAYLAND-1 }"
    H eval 'hl.monitor({ output = "PROBE-1", mode = "1280x720", position = "1280x0", scale = 1 })'
    sleep 1
    mons "11. eval full rule without mirror: mirror gone?"

    H eval 'hl.monitor({ output = "PROBE-1", mirror = "" })'
    sleep 1
    mons '12. eval partial { mirror = "" }: mirror gone?'
    H eval 'hl.monitor({ output = "PROBE-1", mode = "1280x720", position = "1280x0", scale = 1, transform = 0, mirror = "none" })'
    sleep 1
    mons '12b. eval { mirror = "none" }'
    H configerrors

    echo "== 12c. is the file loaded? (a global it sets, read by eval)"
    H eval 'if spectra_displays == nil then error("spectra: displays.lua not loaded") end' || true
    printf 'spectra_displays = 1\n' >>"$state/displays.lua"
    H reload
    sleep 1
    H eval 'if spectra_displays == nil then error("spectra: displays.lua not loaded") end' || true
    H eval 'hl.monitor({ output = "PROBE-1", vrr = 2, bitdepth = 10 })'
    sleep 1
    echo "== 12d. vrr = 2, bitdepth = 10"
    H -j monitors all | jq -c '.[] | select(.name == "PROBE-1") | {vrr, currentFormat, scale, x}'
    H configerrors
    # Windows on a second output, then unplug it.
    H output create headless PROBE-3
    H eval 'hl.monitor({ output = "PROBE-3", mode = "1280x720", position = "2560x0", scale = 1 })'
    sleep 1
    H dispatch 'hl.dsp.focus({ monitor = "PROBE-3" })'
    H dispatch 'hl.dsp.focus({ workspace = "5" })'
    foot >/dev/null 2>&1 &
    sleep 1.5
    H dispatch 'hl.dsp.focus({ workspace = "6" })'
    foot >/dev/null 2>&1 &
    sleep 1.5
    H dispatch 'hl.dsp.focus({ monitor = "WAYLAND-1" })'
    sleep 0.5
    mons "13. windows on PROBE-3 (5, 6)"
    wss
    clients
    H output remove PROBE-3
    sleep 1.5
    mons "14. PROBE-3 removed"
    wss
    clients
    H output create headless PROBE-3
    H eval 'hl.monitor({ output = "PROBE-3", mode = "1280x720", position = "2560x0", scale = 1 })'
    sleep 1.5
    mons "15. PROBE-3 back (same name): do 5 and 6 return?"
    wss
    clients
    H output remove PROBE-3
    sleep 1
    H output create headless PROBE-4
    sleep 1.5
    mons "16. PROBE-3 gone, PROBE-4 (another name) new"
    wss
    H output remove PROBE-4
    sleep 1

    # Every real output gone: the fallback.
    H output remove PROBE-1
    sleep 1
    H dispatch 'hl.dsp.focus({ workspace = "7" })'
    foot >/dev/null 2>&1 &
    sleep 1.5
    H eval 'hl.monitor({ output = "WAYLAND-1", disabled = true })'
    sleep 1.5
    mons "17. WAYLAND-1 off, no output left"
    wss
    clients
    H output create headless PROBE-5
    sleep 1.5
    mons "18. PROBE-5 plugged in while nothing else is on"
    wss
    clients
    H eval 'hl.monitor({ output = "WAYLAND-1", disabled = false })'
    sleep 1.5
    mons "19. WAYLAND-1 on again"
    wss
    clients
} >"$out/facts.txt" 2>&1 || true
cp "$rt/hypr/$HYPR_SIG/hyprland.log" "$out/" 2>/dev/null || true
echo "facts: $out/facts.txt"
