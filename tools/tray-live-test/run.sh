#!/usr/bin/env bash
# The tray node in a real shell, on the live harness (tools/lib/live.sh): fake
# StatusNotifierItems (tools/demo/tray.py) on the sandbox's PRIVATE session
# bus, never a real tray item. Checks that the items appear (tray@1, the
# groups `tray:chat` and `tray`), that a click, a middle click and the wheel
# reach the item, that the menu opens and an entry reaches it, "Move to
# group", that items leave, that no tooltip is published, and `spectra graph`.
# Screenshots and logs land in the out dir.
#   nix develop -c tools/tray-live-test/run.sh [out dir under /tmp/claude-$UID]
# TRAY_SHELL_DIR: another shell tree (default this one's shell/).
# Needs what tools/wifi-live-test needs. No flake check (a render node, user
# namespaces): run it after touching nodes/tray or the bar's popout host.
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
. "$here/../lib/live.sh"
live_outside() {
    local py
    # The fake items' D-Bus bindings and the pointer's Wayland ones.
    py=$(nix build --no-link --print-out-paths --impure --expr "(builtins.getFlake \"git+file://$repo\").inputs.nixpkgs.legacyPackages.\${builtins.currentSystem}.python3.withPackages (ps: [ps.dbus-python ps.pygobject3 ps.pywayland])")
    export PATH=$py/bin:$PATH
    # The fake items name Papirus icons.
    TRAY_ICONS=$(nix build --no-link --print-out-paths --inputs-from "$repo" nixpkgs#papirus-icon-theme)
    export TRAY_ICONS
}
live_init tray-live TRAY "$0" "$@"

# Lumen's desktop entry, for the items' categories (`categories` groups).
mkdir -p "$XDG_DATA_HOME/applications"
printf '[Desktop Entry]\nType=Application\nName=Lumen\nExec=lumen\nCategories=Settings;HardwareSettings;\n' \
    >"$XDG_DATA_HOME/applications/lumen.desktop"

live_hypr
live_bar '"tray:chat", "tray", "spacer"'
cat >>"$SPECTRA_CONFIG" <<'EOL'

[bar.tray]
move_menu = true
# The software renderer draws no shader: untinted, so the icons show.
recolour = false

[[bar.tray.groups]]
name = "chat"
items = ["parley", "huddle"]
EOL
QS_ICON_THEME=Papirus-Dark XDG_DATA_DIRS=${TRAY_ICONS:-}/share:${XDG_DATA_DIRS:-} live_shell
TRAY_TOOLTIP=tooltip-sentinel-4711 python3 "$repo/tools/demo/tray.py" 2>"$rt/tray.log" &
tray_pid=$!
for _ in $(seq 100); do
    grep -q registered "$rt/tray.log" && break
    sleep 0.1
done
sleep 2
live_pointer
live_keyboard
. "$here/scenario.sh"
scenario
if grep -E "TypeError|ReferenceError|Binding loop|qml.*rror" "$rt/shell.log"; then bad "QML errors in the shell's log"; fi
live_finish
