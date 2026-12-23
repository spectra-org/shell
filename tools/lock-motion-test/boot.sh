#!/usr/bin/env bash
# The lock at session start (192), in a real Hyprland nested in a headless
# labwc (tools/sandbox, the demo's device jail; never the session's
# Hyprland): the full shell starts with no daemon and a state cache saying
# `[lock] at_start`. Hyprland's log must show the session lock before any of
# the shell's layer surfaces maps (so no frame shows the desktop), the lock
# debug log a lock shown whole at once; grim (on the nested Hyprland only)
# takes frames for the eye. Writes PASS/FAIL lines to <out>/result.txt.
#   tools/lock-motion-test/boot.sh <out dir under /tmp/claude-$UID>
# Needs labwc, wlr-randr, grim, jq and qs on PATH (the dev shell).
set -Eeuo pipefail
here=$(dirname "$(readlink -f "$0")")
repo=$(readlink -f "$here/../..")
. "$repo/tools/lib/sandbox.sh"
sandbox_reexec "$0" "$@"
. "$repo/tools/demo/stage.sh"
hypr=${LOCK_HYPRLAND:-$(readlink -f "$(command -v Hyprland)")}
node=
for n in /dev/dri/renderD*; do [ -e "$n" ] && node=$n && break; done
jail_reexec "$node" "$(readlink -f "$0")" "$@"
out=$1
rt=$XDG_RUNTIME_DIR
PATH=$(dirname "$hypr"):$PATH
mkdir -p "$out"
cat >"$rt/hyprland.lua" <<'EOF'
hl.monitor({ output = "WAYLAND-1", mode = "1920x1080", position = "0x0", scale = 1 })
hl.config({
    xwayland = { enabled = false },
    ecosystem = { no_update_news = true, no_donation_nag = true },
    misc = { disable_hyprland_logo = true, disable_splash_rendering = true },
    debug = { disable_logs = false },
})
EOF
host_up "$rt" "$node"
hypr_up "$rt" "$hypr" "$rt/hyprland.lua"
export WAYLAND_DISPLAY=$HYPR_WL HYPRLAND_INSTANCE_SIGNATURE=$HYPR_SIG
log=$out/result.txt
: >"$log"
check() { # check <what> <ok?> <detail>
    if [ "$2" = 1 ]; then echo "PASS $1 ($3)" >>"$log"; else echo "FAIL $1: $3" >>"$log"; fi
}

# The cache a daemon left: the default state's look, a wallpaper, `at_start`
# and cards (the drawer must be out from the first frame too).
wall=$repo/tools/gallery/icons/covers/c2.png
mkdir -p "$XDG_STATE_HOME/spectra"
jq --arg w "$wall" '{version: 1, roles, bar, dock, look, theme, media, weather,
    wallpaper: {"WAYLAND-1": {path: $w, fit: "cover"}}, lock: (.lock + {at_start: true,
    default: (.lock.default + {entries: ["clock", "date", "password", "weather", "battery", "media", "notifications"]})})}' \
    "$repo/crates/spectra/tests/fixtures/state-default.json" >"$XDG_STATE_HOME/spectra/state-cache.json"
cp -rL "$repo/shell" "$rt/cfg"
hlog=$rt/hypr/$HYPR_SIG/hyprland.log
before=$(wc -l <"$hlog")
SPECTRA_LOCK_DEBUG=1 SPECTRA_SOCKET=$rt/no-daemon.sock QT_QPA_PLATFORM=wayland \
    qs -p "$rt/cfg/shell.qml" >"$out/qs.log" 2>&1 &
for i in $(seq -w 0 39); do
    grim "$out/frame-$i.png" 2>/dev/null || true
    sleep 0.05
done
sleep 3
tail -n +"$((before + 1))" "$hlog" >"$out/hyprland.log"
cp "$XDG_STATE_HOME/spectra/lock-debug.log" "$out/" 2>/dev/null || true
hyprctl -i "$HYPR_SIG" layers >"$out/layers.txt" 2>&1 || true

# The first session lock and the first layer surface mapped (line numbers).
lock_at=$(grep -n -m1 "Session got locked" "$out/hyprland.log" | cut -d: -f1 || true)
layer_at=$(grep -n -m1 -E "LayerSurface [0-9a-f]+ mapped" "$out/hyprland.log" | cut -d: -f1 || true)
check "a session lock was made" "$([ -n "$lock_at" ] && echo 1)" "line ${lock_at:-none}"
check "the lock before any layer maps" "$([ -n "$lock_at" ] && { [ -z "$layer_at" ] || [ "$lock_at" -lt "$layer_at" ]; } && echo 1)" "lock line ${lock_at:-none}, first layer map ${layer_at:-none}"
check "shown whole at once" "$(grep -q "lock-in: shown at once" "$out/lock-debug.log" 2>/dev/null && ! grep -q "lock-in motion starts" "$out/lock-debug.log" && echo 1)" "$(grep -c "" "$out/lock-debug.log" 2>/dev/null || echo 0) debug lines"
qmlerr() { grep -E "TypeError|ReferenceError|caused by|ERROR.* qml" "$out/qs.log" || true; }
check "no QML error" "$([ -z "$(qmlerr)" ] && echo 1)" "$(qmlerr | head -3 | tr "\n" " ")"
cat "$log"
grep -q FAIL "$log" && exit 1 || exit 0
