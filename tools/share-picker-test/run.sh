#!/usr/bin/env bash
# Runs the share picker's rules (sharepicker/xdph.js, picker.js) in qs,
# off-screen and isolated (no Wayland, D-Bus or daemon).
# nix develop -c tools/share-picker-test/run.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
shell=$here/../../shell/modules
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "run.sh: qs not found (run in nix develop or set QS)" >&2
    exit 1
}
rt=$(mktemp -d "${TMPDIR:-/tmp}/spectra-share-picker.XXXXXX")
trap 'rm -r "$rt"' EXIT
mkdir -p "$rt/cfg/sharepicker"
cp "$here/shell.qml" "$here/columns_test.js" "$rt/cfg/"
cp "$shell/sharepicker/xdph.js" "$shell/sharepicker/picker.js" "$shell/sharepicker/columns.js" "$rt/cfg/sharepicker/"
log=$(env -i HOME="$HOME" PATH="$PATH" XDG_RUNTIME_DIR="$rt" QT_QPA_PLATFORM=offscreen \
    timeout 30 "$qs" -p "$rt/cfg/shell.qml" 2>&1) || true
grep -E "SHARE|ERROR|TypeError|ReferenceError|SyntaxError" <<<"$log" | sed 's/.*SHARE/SHARE/'
grep -q "SHARE OK" <<<"$log"
