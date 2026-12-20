#!/usr/bin/env bash
# Display settings end to end (182): the daemon on a real Hyprland nested in
# a headless labwc (tools/sandbox, the demo's device jail), its extra
# outputs headless ones made and removed with `hyprctl output`. Tries,
# reverts, keeps, a profile on replug, the kept file after a reload, the
# window rescue. Never the session's Hyprland or monitors.
#   tools/displays-test/live.sh <spectra bin dir> <out dir under /tmp/claude-$UID>
# Needs labwc, wlr-randr, jq, foot, socat and Hyprland 0.57 (DISPLAYS_HYPRLAND)
# on PATH. Prints PASS/FAIL per step to <out>/live.txt.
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
bin=$(readlink -f "$1")
out=$2
rt=$XDG_RUNTIME_DIR
PATH=$bin:$(dirname "$hypr"):$PATH
state=$XDG_STATE_HOME/spectra
mkdir -p "$state" "$out"
: >"$rt/include.lua"

cat >"$rt/hyprland.lua" <<EOF
hl.monitor({ output = "WAYLAND-1", mode = "1280x720", position = "0x0", scale = 1 })
hl.config({
    xwayland = { enabled = false },
    ecosystem = { no_update_news = true, no_donation_nag = true },
    misc = { disable_hyprland_logo = true, disable_splash_rendering = true },
})
-- The include line goes in here later (step 6).
pcall(dofile, "$rt/include.lua")
EOF
printf '%s\n' '[monitors]' 'main = "PROBE-1"' '[displays]' 'confirm_s = 5' >>"$SPECTRA_CONFIG"

host_up "$rt" "$node"
hypr_up "$rt" "$hypr" "$rt/hyprland.lua"
export WAYLAND_DISPLAY=$HYPR_WL HYPRLAND_INSTANCE_SIGNATURE=$HYPR_SIG
H() { hyprctl -i "$HYPR_SIG" "$@"; }
mon() { H -j monitors all | jq -r --arg n "$1" '.[] | select(.name == $n) | "\(.disabled) \(.x) \(.y) \(.scale)"'; }
ws_on() { H -j workspaces | jq -r --arg w "$1" '.[] | select(.id == ($w | tonumber)) | .monitor'; }
send() { printf '%s\n' "$1" | socat -t 1 - "UNIX-CONNECT:$SPECTRA_SOCKET" >/dev/null; }
log=$out/live.txt
: >"$log"
check() { # check <what> <want> <got>
    if [ "$2" = "$3" ]; then echo "PASS $1 ($3)" >>"$log"; else echo "FAIL $1: want '$2', got '$3'" >>"$log"; fi
}

H output create headless PROBE-1
H eval 'hl.monitor({ output = "PROBE-1", mode = "1280x720", position = "1280x0", scale = 1 })'
sleep 1
spectra daemon >"$rt/daemon.log" 2>&1 &
for _ in $(seq 100); do
    [ -S "$SPECTRA_SOCKET" ] && break
    sleep 0.1
done
sleep 2
{
    echo "== list"
    spectra displays list
} >>"$log" 2>&1

# 1. Only WAYLAND-1, no answer: back after 5 s.
spectra displays only WAYLAND-1 2>>"$log"
sleep 1
check "1 only: PROBE-1 off" "true" "$(mon PROBE-1 | cut -d' ' -f1)"
sleep 6
check "1 no answer: PROBE-1 back on at 1280" "false 1280 0 1" "$(mon PROBE-1)"

# 2. PROBE-1 to the left at 125 %, kept.
send '{"type":"displays_apply","outputs":[{"output":"PROBE-1","enabled":true,"mode":{"width":1280,"height":720,"refresh":60},"x":-1024,"y":0,"scale":1.25}]}'
sleep 1
check "2 tried: left at 125 %" "false -1024 0 1.25" "$(mon PROBE-1)"
spectra displays keep
sleep 1
check "2 kept file" "1" "$(grep -c 'output = "PROBE-1", disabled = false, mode = "1280x720@60", position = "-1024x0", scale = 1.25' "$state/displays.lua")"
sleep 5
check "2 kept: still left after the countdown" "false -1024 0 1.25" "$(mon PROBE-1)"

# 3. Unplugged and plugged back: Hyprland places it its own way (no rule
#    loads the file yet); the profile puts it back.
H output remove PROBE-1
sleep 1.5
# Drops the rules eval'd so far: only the daemon can place it now.
H reload
sleep 1
check "3 a set without PROBE-1: notice" "true" "$(
    spectra displays list >/dev/null
    echo '{}' | socat -t 1 - "UNIX-CONNECT:$SPECTRA_SOCKET" | grep -m1 '"type":"state"' | jq -r '.displays.new_set'
)"
H output create headless PROBE-1
sleep 2
check "3 profile on replug" "false -1024 0 1.25" "$(mon PROBE-1)"
check "3 the daemon applied it" "1" "$(grep -c "applying the saved layout" "$rt/daemon.log")"

# 4. The rescue: workspace 5 on PROBE-2; PROBE-2 unplugged: Hyprland puts it
#    on WAYLAND-1 (nested 0.57.2), the daemon on the main monitor (PROBE-1).
H output create headless PROBE-2
H eval 'hl.monitor({ output = "PROBE-2", mode = "1280x720", position = "1280x0", scale = 1 })'
sleep 1
H dispatch 'hl.dsp.focus({ monitor = "PROBE-2" })'
H dispatch 'hl.dsp.focus({ workspace = "5" })'
foot >/dev/null 2>&1 &
sleep 1.5
H dispatch 'hl.dsp.focus({ monitor = "PROBE-1" })'
H dispatch 'hl.dsp.focus({ workspace = "7" })'
sleep 1
check "4 workspace 5 on PROBE-2" "PROBE-2" "$(ws_on 5)"
H output remove PROBE-2
sleep 2
check "4 unplugged: 5 on the main monitor" "PROBE-1" "$(ws_on 5)"
check "4 the daemon moved it" "1" "$(grep -c 'workspace 5 to PROBE-1' "$rt/daemon.log")"
H output create headless PROBE-2
sleep 2
check "4 back: 5 home again" "PROBE-2" "$(ws_on 5)"

# 5. Identify and the export.
spectra displays identify
check "5 export has PROBE-1" "1" "$(spectra displays export lua | grep -c '"PROBE-1"')"

# 6. The include line in place: the file is loaded, and a kept layout
#    survives `hyprctl reload` (eval'd rules don't).
spectra displays include-line >"$rt/include.lua"
H reload
sleep 2
check "6 loaded" "" "$(spectra displays list | grep 'does not load' || true)"
check "6 after reload: still the kept layout" "false -1024 0 1.25" "$(mon PROBE-1)"

{
    echo "== list"
    spectra displays list
    echo "== displays.lua"
    cat "$state/displays.lua"
    echo "== monitors"
    H -j monitors all | jq -c '.[] | {name, disabled, x, y, scale}'
    echo "== daemon log (displays)"
    grep -i "displays\|monitors" "$rt/daemon.log" | tail -20
} >>"$log" 2>&1
echo "live: $log"
