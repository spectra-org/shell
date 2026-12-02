#!/usr/bin/env bash
# Runs the bar's own-window glyph tests in qs, off-screen and isolated
# (no Wayland, D-Bus or daemon).
# nix develop -c tools/window-symbols-test/run.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "run.sh: qs not found (run in nix develop or set QS)" >&2
    exit 1
}
rt=$(mktemp -d "${TMPDIR:-/tmp}/spectra-winsym.XXXXXX")
trap 'rm -r "$rt"' EXIT
mkdir "$rt/cfg"
cp "$here/shell.qml" "$here/../../shell/modules/bar/ownWindows.js" "$rt/cfg/"
log=$(env -i HOME="$HOME" PATH="$PATH" XDG_RUNTIME_DIR="$rt" QT_QPA_PLATFORM=offscreen \
    timeout 30 "$qs" -p "$rt/cfg/shell.qml" 2>&1) || true
grep -E "WINSYM|ERROR|TypeError|ReferenceError|SyntaxError" <<<"$log" | sed 's/.*WINSYM/WINSYM/'
grep -q "WINSYM OK" <<<"$log"
