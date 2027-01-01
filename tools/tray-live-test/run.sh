#!/usr/bin/env bash
# The tray node in a real shell: `spectra shell` on a real Hyprland nested in
# a headless labwc (tools/demo/stage.sh: inside tools/sandbox and a device
# jail), fake StatusNotifierItems (tools/demo/tray.py) on the sandbox's
# PRIVATE session bus, never a real tray item, and a virtual pointer
# (tools/demo/pointer.py) on the nested Hyprland only. Checks that the items
# appear (tray@1, the groups `tray:chat` and `tray`), that a click, a middle
# click and the wheel reach the item, that the menu opens and an entry
# reaches it, "Move to group", that items leave, that no tooltip is
# published, and `spectra graph`. Screenshots and logs land in the out dir.
#   nix develop -c tools/tray-live-test/run.sh [out dir under /tmp/claude-$UID]
# TRAY_SHELL_DIR: another shell tree (default this one's shell/).
# Needs what tools/wifi-live-test needs. No flake check (a render node, user
# namespaces): run it after touching nodes/tray or the bar's popout host.
set -Eeuo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
repo=$(cd "$here/../.." && pwd)
if [ "${SPECTRA_SANDBOX:-}" != 1 ]; then
    TRAY_HYPRLAND=${TRAY_HYPRLAND:-$(command -v Hyprland || true)}
    [ -n "$TRAY_HYPRLAND" ] && TRAY_HYPRLAND=$(readlink -f "$TRAY_HYPRLAND")
    export TRAY_HYPRLAND
    # The tools the sandbox's PATH may lack, from the flake's nixpkgs.
    missing=()
    for t in labwc wlr-randr wtype grim; do command -v "$t" >/dev/null || missing+=("nixpkgs#$t"); done
    [ -n "${DEMO_VPTR_XML:-}" ] || missing+=("nixpkgs#wlr-protocols")
    if [ ${#missing[@]} -gt 0 ]; then
        for p in $(nix build --no-link --print-out-paths --inputs-from "$repo" "${missing[@]}"); do
            [ -d "$p/bin" ] && PATH=$p/bin:$PATH
            [ -f "$p/share/wlr-protocols/unstable/wlr-virtual-pointer-unstable-v1.xml" ] &&
                export DEMO_VPTR_XML=$p/share/wlr-protocols/unstable/wlr-virtual-pointer-unstable-v1.xml
        done
    fi
    # The fake items' D-Bus bindings and the pointer's Wayland ones.
    py=$(nix build --no-link --print-out-paths --impure --expr "(builtins.getFlake \"git+file://$repo\").inputs.nixpkgs.legacyPackages.\${builtins.currentSystem}.python3.withPackages (ps: [ps.dbus-python ps.pygobject3 ps.pywayland])")
    export PATH=$py/bin:$PATH
    # The fake items name Papirus icons.
    TRAY_ICONS=$(nix build --no-link --print-out-paths --inputs-from "$repo" nixpkgs#papirus-icon-theme)
    export TRAY_ICONS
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
hypr=${TRAY_HYPRLAND:-}
for b in "$bin" "$hypr"; do
    [ -x "$b" ] || {
        echo "tray-live: missing ${b:-Hyprland} (cargo build)" >&2
        exit 2
    }
done
PATH=$(dirname "$bin"):$PATH
export PATH LANG=C.UTF-8 LC_ALL=C.UTF-8 SPECTRA_FONT_DIR=$repo/shell/assets/fonts

fail=0
bad() {
    echo "tray-live: FAIL $*" >&2
    fail=1
}
ok() { echo "tray-live: ok $*"; }
logs() {
    cp "$rt"/*.log "$out/" 2>/dev/null || true
    cp "$rt"/hypr/*/hyprland.log "$out/" 2>/dev/null || true
}
trap 'echo "tray-live: failed: $BASH_COMMAND" >&2; logs' ERR

# Lumen's desktop entry, for the items' categories (`categories` groups).
mkdir -p "$XDG_DATA_HOME/applications"
printf '[Desktop Entry]\nType=Application\nName=Lumen\nExec=lumen\nCategories=Settings;HardwareSettings;\n' \
    >"$XDG_DATA_HOME/applications/lumen.desktop"

host_up "$rt" "$node"
cat >"$rt/hyprland.lua" <<'EOL'
hl.monitor({ output = "WAYLAND-1", mode = "1920x1080", position = "0x0", scale = "1" })
hl.config({
    xwayland = { enabled = false },
    ecosystem = { no_update_news = true, no_donation_nag = true },
    misc = { disable_hyprland_logo = true, disable_splash_rendering = true, force_default_wallpaper = 0 },
    animations = { enabled = false },
    cursor = { no_hardware_cursors = 1 },
})
hl.layer_rule({ match = { namespace = "spectra-bar-popout" }, no_anim = true })
EOL
hypr_up "$rt" "$hypr" "$rt/hyprland.lua"
export WAYLAND_DISPLAY=$HYPR_WL HYPRLAND_INSTANCE_SIGNATURE=$HYPR_SIG
hc() { hyprctl -i "$HYPR_SIG" "$@"; }

cat >>"$SPECTRA_CONFIG" <<'EOL'

[bar]
entries = ["tray:chat", "tray", "spacer"]

[bar.tray]
move_menu = true
# The software renderer draws no shader: untinted, so the icons show.
recolour = false

[[bar.tray.groups]]
name = "chat"
items = ["parley", "huddle"]

[welcome]
enable = false
EOL
QS_ICON_THEME=Papirus-Dark XDG_DATA_DIRS=${TRAY_ICONS:-}/share:${XDG_DATA_DIRS:-} \
    QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software SPECTRA_LOCK_PREVIEW=1 SPECTRA_NODES=$repo/nodes \
    "$bin" shell --shell-dir "${TRAY_SHELL_DIR:-$repo/shell}" >"$rt/shell.log" 2>&1 &
for _ in $(seq 150); do
    hc layers -j 2>/dev/null | grep -q '"spectra-bar"' && break
    sleep 0.2
done
sleep 3
TRAY_TOOLTIP=tooltip-sentinel-4711 python3 "$repo/tools/demo/tray.py" 2>"$rt/tray.log" &
tray_pid=$!
for _ in $(seq 100); do
    grep -q registered "$rt/tray.log" && break
    sleep 0.1
done
sleep 2
. "$repo/tools/demo/pointer.sh"
pointer_up "$rt"
wtype -s 3600000 -k Shift_L >/dev/null 2>&1 &
sleep 0.5
shot() { grim "$out/$1.png"; }

. "$here/scenario.sh"
scenario

logs
if grep -E "TypeError|ReferenceError|Binding loop|qml.*rror" "$rt/shell.log"; then bad "QML errors in the shell's log"; fi
if [ "$fail" = 0 ]; then echo "tray-live: ok ($out)"; else echo "tray-live: logs and shots in $out" >&2; fi
exit "$fail"
