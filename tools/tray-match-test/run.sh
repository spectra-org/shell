#!/usr/bin/env bash
# Runs the bar's tray category matching tests in qs, off-screen and isolated
# (no Wayland, D-Bus or daemon).
# nix develop -c tools/tray-match-test/run.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "run.sh: qs not found (run in nix develop or set QS)" >&2
    exit 1
}
rt=$(mktemp -d "${TMPDIR:-/tmp}/spectra-traymatch.XXXXXX")
trap 'rm -r "$rt"' EXIT
mkdir "$rt/cfg"
cp "$here/shell.qml" "$here"/../../nodes/tray/{trayMatch,groups,itemKeys}.js "$rt/cfg/"
log=$(env -i HOME="$HOME" PATH="$PATH" XDG_RUNTIME_DIR="$rt" QT_QPA_PLATFORM=offscreen \
    timeout 30 "$qs" -p "$rt/cfg/shell.qml" 2>&1) || true
grep -E "TRAYMATCH|ERROR|TypeError|ReferenceError|SyntaxError" <<<"$log" | sed 's/.*TRAYMATCH/TRAYMATCH/'
grep -q "TRAYMATCH OK" <<<"$log"
