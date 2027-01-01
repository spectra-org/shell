#!/usr/bin/env bash
# The app entries as views (198: nodes/home, nodes/connect, nodes/nextcloud)
# in a real shell: `spectra shell` on a real Hyprland nested in a headless
# labwc (tools/demo/stage.sh: inside tools/sandbox and a device jail) with a
# virtual pointer on the nested Hyprland only. A probe node feeds the three
# made-up data (no app service, no server). Checks that each entry opens its
# popout view on hover and stays on a click, that the launcher's device row
# opens the connect menu, and `spectra graph`. Screenshots and logs land in
# the out dir.
#   nix develop -c tools/app-entries-test/run.sh [out dir under /tmp/claude-$UID]
# Needs what tools/wifi-live-test needs. No flake check (a render node, user
# namespaces): run it after touching these nodes or their entries.
set -Eeuo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
repo=$(cd "$here/../.." && pwd)
if [ "${SPECTRA_SANDBOX:-}" != 1 ]; then
    APPS_HYPRLAND=${APPS_HYPRLAND:-$(command -v Hyprland || true)}
    [ -n "$APPS_HYPRLAND" ] && APPS_HYPRLAND=$(readlink -f "$APPS_HYPRLAND")
    export APPS_HYPRLAND
    # The tools the sandbox's PATH may lack, from the flake's nixpkgs.
    missing=()
    for t in labwc wlr-randr grim; do command -v "$t" >/dev/null || missing+=("nixpkgs#$t"); done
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
hypr=${APPS_HYPRLAND:-}
for b in "$bin" "$hypr"; do
    [ -x "$b" ] || {
        echo "app-entries: missing ${b:-Hyprland} (cargo build)" >&2
        exit 2
    }
done
export PATH=$(dirname "$bin"):$PATH LANG=C.UTF-8 LC_ALL=C.UTF-8 SPECTRA_FONT_DIR=$repo/shell/assets/fonts

fail=0
bad() {
    echo "app-entries: FAIL $*" >&2
    fail=1
}
ok() { echo "app-entries: ok $*"; }
logs() {
    cp "$rt"/*.log "$out/" 2>/dev/null || true
}
trap 'echo "app-entries: failed: $BASH_COMMAND" >&2; logs' ERR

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

mkdir -p "$rt/nodes/probe"
printf 'name = "probe"\nprocess = "qs"\nalways = true\n' >"$rt/nodes/probe/node.toml"
cp "$here/Probe.qml" "$rt/nodes/probe/Node.qml"
for f in FakeHome FakeConnect; do
    sed '/^pragma Singleton$/d' "$repo/tools/gallery/pages/$f.qml" >"$rt/nodes/probe/$f.qml"
done

printf '\n[bar]\nentries = ["spacer", "home", "nextcloud", "connect"]\n\n[welcome]\nenable = false\n' >>"$SPECTRA_CONFIG"
QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software SPECTRA_LOCK_PREVIEW=1 SPECTRA_NODES=$repo/nodes:$rt/nodes \
    "$bin" shell --shell-dir "$repo/shell" >"$rt/shell.log" 2>&1 &
for _ in $(seq 150); do
    hc layers -j 2>/dev/null | grep -q '"spectra-bar"' && break
    sleep 0.2
done
sleep 5
. "$repo/tools/demo/pointer.sh"
pointer_up "$rt"

shot() { grim "$out/$1.png"; }
popout() { hc layers -j | grep -q '"spectra-bar-popout"'; }
closed() {
    ptr_away
    sleep 1.5
    popout || return 0
    # A pinned one closes on a click outside.
    ptr_glide 960 500 300
    sleep 0.5
    ptr_click
    sleep 1.5
    ! popout
}
shot bar

# Each entry's centre from the screen's bottom (the bar's last three).
check() { # name, y
    ptr_glide 25 "$2" 300
    sleep 1.5
    shot "$1-hover"
    if popout; then ok "$1 opens its popout on hover"; else bad "$1: no popout on hover"; fi
    ptr_click
    sleep 0.5
    ptr_away
    sleep 1.5
    shot "$1-pinned"
    if popout; then ok "$1 stays after a click"; else bad "$1: not pinned"; fi
    closed || bad "$1: the popout does not close"
}
check home "${HOME_Y:-950}"
check nextcloud "${NEXTCLOUD_Y:-1008}"
check connect "${CONNECT_Y:-1050}"

"$(command -v qs)" ipc -p "$repo/shell" call probe devices >>"$rt/ipc.log" 2>&1 || bad "the probe's ipc call failed"
sleep 1.5
shot devices
if popout; then ok "the launcher's device row opens the connect menu"; else bad "no connect menu from the device row"; fi
closed || bad "the connect menu does not close"

"$bin" graph >"$out/graph.txt" || bad "spectra graph fails"
g=$("$bin" graph --json)
for n in home connect nextcloud; do
    jq -e --arg n "$n" '.nodes[] | select(.name == $n)' >/dev/null <<<"$g" && ok "the $n node is in the graph" || bad "no $n node"
done
jq -e '.absent == []' >/dev/null <<<"$g" && ok "nothing unserved" || bad "a need is absent"

logs
log=$(sed 's/\x1b\[[0-9;]*m//g' "$rt/shell.log")
errors=$(grep -E '\.(qml|js)(:[0-9]+(:[0-9]+)?:|\[[0-9]+:)|is not a type|is not installed|Type [^ ]+ unavailable|Failed to load|ReferenceError|TypeError|SyntaxError|router: ' <<<"$log" | grep -v 'fonts\|FontLoader' || true)
[ -z "$errors" ] || bad "QML or router errors: $(head -5 <<<"$errors")"
if [ "$fail" = 0 ]; then echo "app-entries: ok ($out)"; else echo "app-entries: logs and shots in $out" >&2; fi
exit "$fail"
