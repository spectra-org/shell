#!/usr/bin/env bash
# Runs the volume key tests in qs, off-screen and
# isolated (no Wayland, PipeWire, D-Bus or daemon).
# nix develop -c tools/shortcut-test/run.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "run.sh: qs not found (run in nix develop or set QS)" >&2
    exit 1
}
rt=$(mktemp -d "${TMPDIR:-/tmp}/spectra-shortcuts.XXXXXX")
trap 'rm -r "$rt"' EXIT
mkdir "$rt/cfg"
cp "$here/shell.qml" "$here/../../shell/modules/audio/keys.js" "$rt/cfg/"
log=$(env -i HOME="$HOME" PATH="$PATH" XDG_RUNTIME_DIR="$rt" QT_QPA_PLATFORM=offscreen \
    timeout 30 "$qs" -p "$rt/cfg/shell.qml" 2>&1) || true
grep -E "SHORTCUTS|ERROR|TypeError|ReferenceError|SyntaxError" <<<"$log" | sed 's/.*SHORTCUTS/SHORTCUTS/'
grep -q "SHORTCUTS OK" <<<"$log"
