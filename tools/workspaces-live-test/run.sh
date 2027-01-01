#!/usr/bin/env bash
# The workspaces node (198) in a real shell: `spectra shell` on a real
# Hyprland nested in a headless labwc (tools/demo/stage.sh: inside
# tools/sandbox and a device jail) and a virtual pointer (tools/demo/
# pointer.py) on the nested Hyprland only; every hyprctl goes to that
# instance (-i). Checks workspaces@1 as the bar gets it, switching
# workspaces with hyprctl, clicking and scrolling the bar's workspaces,
# a special workspace (opened with hyprctl, closed from the bar), a
# window's app and glyph but never its title, `spectra graph`, and the
# delay the router adds to a workspace switch (a probe node in the same qs
# times the state against Quickshell's own monitor binding, today's path).
# Screenshots and logs land in the out dir.
#   nix develop -c tools/workspaces-live-test/run.sh [out dir under /tmp/claude-$UID]
# WS_SHELL_DIR: another shell tree (default this one's shell/).
# Needs a built spectra (SPECTRA_BIN, else $CARGO_TARGET_DIR/debug/spectra),
# Hyprland 0.57+ (WS_HYPRLAND, else on PATH), labwc, wlr-randr, wtype,
# grim, foot, python3 with pywayland and the wlr-virtual-pointer XML; the
# script fetches the missing tools before the sandbox. No flake check (a
# render node, user namespaces): run it after touching nodes/workspaces.
set -Eeuo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
repo=$(cd "$here/../.." && pwd)
if [ "${SPECTRA_SANDBOX:-}" != 1 ]; then
    WS_HYPRLAND=${WS_HYPRLAND:-$(command -v Hyprland || true)}
    [ -n "$WS_HYPRLAND" ] && WS_HYPRLAND=$(readlink -f "$WS_HYPRLAND")
    export WS_HYPRLAND
    missing=()
    for t in labwc wlr-randr wtype grim foot; do command -v "$t" >/dev/null || missing+=("nixpkgs#$t"); done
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
node=
for n in /dev/dri/renderD*; do
    [ -e "$n" ] && node=$n && break
done
jail_reexec "$node" "$(readlink -f "$0")" "${args[@]}"
mkdir -p "$out"
rt=$XDG_RUNTIME_DIR
target=${CARGO_TARGET_DIR:-$repo/target}
bin=${SPECTRA_BIN:-$target/debug/spectra}
hypr=${WS_HYPRLAND:-}
for b in "$bin" "$hypr"; do
    [ -x "$b" ] || {
        echo "ws-live: missing ${b:-Hyprland} (cargo build)" >&2
        exit 2
    }
done
PATH=$(dirname "$bin"):$PATH
export PATH LANG=C.UTF-8 LC_ALL=C.UTF-8 SPECTRA_FONT_DIR=$repo/shell/assets/fonts

fail=0
bad() {
    echo "ws-live: FAIL $*" >&2
    fail=1
}
ok() { echo "ws-live: ok $*"; }
logs() {
    cp "$rt"/*.log "$out/" 2>/dev/null || true
    cp "$rt"/hypr/*/hyprland.log "$out/" 2>/dev/null || true
}
trap 'echo "ws-live: failed: $BASH_COMMAND" >&2; logs' ERR

host_up "$rt" "$node"
cat >"$rt/hyprland.lua" <<'LUA'
hl.monitor({ output = "WAYLAND-1", mode = "1920x1080", position = "0x0", scale = "1" })
hl.config({
    xwayland = { enabled = false },
    ecosystem = { no_update_news = true, no_donation_nag = true },
    misc = { disable_hyprland_logo = true, disable_splash_rendering = true, force_default_wallpaper = 0 },
    animations = { enabled = false },
    cursor = { no_hardware_cursors = 1 },
})
LUA
hypr_up "$rt" "$hypr" "$rt/hyprland.lua"
export WAYLAND_DISPLAY=$HYPR_WL HYPRLAND_INSTANCE_SIGNATURE=$HYPR_SIG
hc() { hyprctl -i "$HYPR_SIG" "$@"; }

# The probe: a QML node in the shell's qs, a consumer of workspaces@1 that
# logs how much later than Quickshell's monitor binding the state shows a
# new active workspace ("WSLAT <id> <ms>").
mkdir -p "$rt/nodes/wsprobe"
cat >"$rt/nodes/wsprobe/node.toml" <<'TOML'
name = "wsprobe"
needs = ["workspaces@1"]
process = "qs"
always = true
TOML
cat >"$rt/nodes/wsprobe/Node.qml" <<'QML'
import QtQuick
import Quickshell.Hyprland
import Spectra.Contracts

Workspaces {
    id: probe
    node: "wsprobe"
    property var seen: ({})
    property int shown: -1
    readonly property int direct: Hyprland.monitors.values[0]?.activeWorkspace?.id ?? 0
    onDirectChanged: seen[direct] = Date.now()
    onStateChanged: {
        const a = state.monitors?.[0]?.active ?? 0;
        if (a === shown)
            return;
        shown = a;
        if (seen[a])
            console.warn("WSLAT " + a + " " + (Date.now() - seen[a]));
    }
}
QML

printf '\n[bar]\nentries = ["workspaces", "spacer", "clock"]\n\n[welcome]\nenable = false\n' >>"$SPECTRA_CONFIG"
QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software SPECTRA_LOCK_PREVIEW=1 SPECTRA_NODES=$repo/nodes:$rt/nodes \
    "$bin" shell --shell-dir "${WS_SHELL_DIR:-$repo/shell}" >"$rt/shell.log" 2>&1 &
for _ in $(seq 150); do
    hc layers -j 2>/dev/null | grep -q '"spectra-bar"' && break
    sleep 0.2
done
sleep 3
. "$repo/tools/demo/pointer.sh"
pointer_up "$rt"
wtype -s 3600000 -k Shift_L >/dev/null 2>&1 &
sleep 0.5
shot() { grim "$out/$1.png"; }

. "$here/scenario.sh"
scenario

logs
if [ "$fail" = 0 ]; then echo "ws-live: ok ($out)"; else echo "ws-live: logs and shots in $out" >&2; fi
exit "$fail"
