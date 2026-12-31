#!/usr/bin/env bash
# Runs the bar's radios glyph tests (177 RA2) in qs, off-screen and isolated
# (no Wayland, D-Bus or daemon).
# nix develop -c tools/radios-test/run.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "run.sh: qs not found (run in nix develop or set QS)" >&2
    exit 1
}
rt=$(mktemp -d "${TMPDIR:-/tmp}/spectra-radios.XXXXXX")
trap 'rm -r "$rt"' EXIT
mkdir "$rt/cfg"
cp "$here/shell.qml" "$here/../../shell/designs/minimal/radios/glyphs.js" "$here/../../nodes/network/item.js" "$rt/cfg/"
cp "$here/../../nodes/bluetooth/item.js" "$rt/cfg/btitem.js"
log=$(env -i HOME="$HOME" PATH="$PATH" XDG_RUNTIME_DIR="$rt" QT_QPA_PLATFORM=offscreen \
    timeout 30 "$qs" -p "$rt/cfg/shell.qml" 2>&1) || true
grep -E "RADIOS|ERROR|TypeError|ReferenceError|SyntaxError" <<<"$log" | sed 's/.*RADIOS/RADIOS/'
grep -q "RADIOS OK" <<<"$log"
