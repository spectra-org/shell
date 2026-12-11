#!/usr/bin/env bash
# The connect menu (175) picks its device as the owner asked: it opens on the
# first configured device in reach, else the one chosen before, else the
# first row; only a click or a key selects, hover never. The real
# ConnectPopoutContent in qs, off-screen and isolated (no Wayland, session
# bus or daemon). nix develop -c tools/connect-menu-test/run.sh [shell dir]
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
tree=$(cd "${1:-$repo/shell}" && pwd)
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "run.sh: qs not found (run in nix develop or set QS)" >&2
    exit 1
}
rt=$(mktemp -d "${TMPDIR:-/tmp}/spectra-connectmenu.XXXXXX")
trap 'rm -rf "$rt"' EXIT
mkdir "$rt/cfg"
cp "$here/shell.qml" "$rt/cfg/"
ln -s "$tree" "$rt/cfg/shell"
log=$(env -i HOME="$rt/home" PATH="$PATH" XDG_RUNTIME_DIR="$rt" XDG_STATE_HOME="$rt/state" \
    XDG_CACHE_HOME="$rt/cache" XDG_CONFIG_HOME="$rt/config" QT_QPA_PLATFORM=offscreen \
    SPECTRA_SOCKET="$rt/s" SPECTRA_FONT_DIR="$repo/shell/assets/fonts" \
    timeout 40 "$qs" -p "$rt/cfg/shell.qml" 2>&1) || true
grep -E "CONNECTMENU|ERROR|TypeError|ReferenceError|Unable to assign|Cannot assign" <<<"$log" | sed 's/.*CONNECTMENU/CONNECTMENU/'
# qs offscreen has no pointer to hover with: hover must not reach the
# selection at all, so the menu and its rows read no hover state.
if grep -nE "onHoveredChanged|onEntered|containsMouse|hovered" "$tree/designs/minimal/connect/ConnectPopoutContent.qml" "$tree/designs/minimal/connect/ConnectDeviceRow.qml"; then
    echo "CONNECTMENU FAIL hover reaches the selection (above)"
    exit 1
fi
grep -q "CONNECTMENU OK" <<<"$log"
