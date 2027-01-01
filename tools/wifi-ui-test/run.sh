#!/usr/bin/env bash
# The Wi-Fi popout (the network node's NetworkPopout.qml) and the Wi-Fi page in qs,
# off-screen and isolated (no Wayland, Hyprland, session bus or daemon): a
# secured row keeps the popout, its row, the typed text and the focus across
# network@1 patches. nix develop -c tools/wifi-ui-test/run.sh [shell dir]
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
tree=$(cd "${1:-$repo/shell}" && pwd)
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "run.sh: qs not found (run in nix develop or set QS)" >&2
    exit 1
}
rt=$(mktemp -d "${TMPDIR:-/tmp}/spectra-wifi-ui.XXXXXX")
trap 'rm -rf "$rt"' EXIT
mkdir "$rt/cfg"
cp "$here/shell.qml" "$rt/cfg/"
ln -s "$tree" "$rt/cfg/shell"
ln -s "$repo/nodes" "$rt/cfg/nodes"
# The node's popout imports Spectra.Contracts and Spectra.Design (.Minimal): here the
# shell sits under shell/, so the aliases name qs.shell.*.
mkdir -p "$rt/imports/Spectra/Contracts" "$rt/imports/Spectra/Design/Minimal"
printf 'module Spectra.Contracts\nimport qs.shell.contracts auto\n' >"$rt/imports/Spectra/Contracts/qmldir"
sed 's/ qs\./ qs.shell./' "$tree/designs/import/Spectra/Design/qmldir" >"$rt/imports/Spectra/Design/qmldir"
sed 's/ qs\./ qs.shell./' "$tree/designs/import/Spectra/Design/Minimal/qmldir" >"$rt/imports/Spectra/Design/Minimal/qmldir"
log=$(env -i HOME="$rt/home" PATH="$PATH" XDG_RUNTIME_DIR="$rt" XDG_STATE_HOME="$rt/state" \
    XDG_CACHE_HOME="$rt/cache" XDG_CONFIG_HOME="$rt/config" QT_QPA_PLATFORM=offscreen QML_IMPORT_PATH="$rt/imports" \
    SPECTRA_SOCKET="$rt/s" SPECTRA_FONT_DIR="$repo/shell/assets/fonts" \
    DBUS_SYSTEM_BUS_ADDRESS="unix:path=$rt/no-bus" DBUS_SESSION_BUS_ADDRESS="unix:path=$rt/no-bus" \
    timeout 40 "$qs" -p "$rt/cfg/shell.qml" 2>&1) || true
grep -E "WIFI|ERROR|TypeError|ReferenceError|Unable to assign|Cannot assign" <<<"$log" | sed 's/.*WIFI/WIFI/'
grep -q "WIFI OK" <<<"$log"
