#!/usr/bin/env bash
# Pieces joined to a screen edge reach it (154): the dock and the launcher
# at "bar" in qs, off-screen and isolated (no Wayland, Hyprland, session
# bus or daemon). nix develop -c tools/edge-test/run.sh [shell dir]
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
tree=$(cd "${1:-$repo/shell}" && pwd)
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "run.sh: qs not found (run in nix develop or set QS)" >&2
    exit 1
}
rt=$(mktemp -d "${TMPDIR:-/tmp}/spectra-edge.XXXXXX")
trap 'rm -rf "$rt"' EXIT
mkdir "$rt/cfg"
cp "$here/shell.qml" "$rt/cfg/"
ln -s "$tree" "$rt/cfg/shell"
log=$(env -i HOME="$rt/home" PATH="$PATH" XDG_RUNTIME_DIR="$rt" XDG_STATE_HOME="$rt/state" \
    XDG_CACHE_HOME="$rt/cache" XDG_CONFIG_HOME="$rt/config" QT_QPA_PLATFORM=offscreen \
    SPECTRA_SOCKET="$rt/s" SPECTRA_FONT_DIR="$repo/shell/assets/fonts" \
    timeout 40 "$qs" -p "$rt/cfg/shell.qml" 2>&1) || true
grep -E "EDGE|ERROR|TypeError|ReferenceError|Unable to assign|Cannot assign" <<<"$log" | sed 's/.*EDGE/EDGE/'
grep -q "EDGE OK" <<<"$log"
