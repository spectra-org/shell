#!/usr/bin/env bash
# Runs the bar's status group tests in qs, off-screen and isolated
# (no Wayland, D-Bus or daemon).
# nix develop -c tools/status-group-test/run.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "run.sh: qs not found (run in nix develop or set QS)" >&2
    exit 1
}
rt=$(mktemp -d "${TMPDIR:-/tmp}/spectra-statusgroup.XXXXXX")
trap 'rm -r "$rt"' EXIT
mkdir "$rt/cfg"
cp "$here/shell.qml" "$here/../../shell/modules/bar/statusGroup.js" "$rt/cfg/"
log=$(env -i HOME="$HOME" PATH="$PATH" XDG_RUNTIME_DIR="$rt" QT_QPA_PLATFORM=offscreen \
    timeout 30 "$qs" -p "$rt/cfg/shell.qml" 2>&1) || true
grep -E "STATUSGROUP|ERROR|TypeError|ReferenceError|SyntaxError" <<<"$log" | sed 's/.*STATUSGROUP/STATUSGROUP/'
grep -q "STATUSGROUP OK" <<<"$log"
