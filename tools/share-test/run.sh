#!/usr/bin/env bash
# Runs the share indicator's scope rules (sharing/scope.js) in qs,
# off-screen and isolated (no Wayland, D-Bus or daemon).
# nix develop -c tools/share-test/run.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
shell=$here/../../shell/modules
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "run.sh: qs not found (run in nix develop or set QS)" >&2
    exit 1
}
rt=$(mktemp -d "${TMPDIR:-/tmp}/spectra-share.XXXXXX")
trap 'rm -r "$rt"' EXIT
mkdir -p "$rt/cfg/sharing"
cp "$here/shell.qml" "$rt/cfg/"
cp "$shell/sharing/scope.js" "$shell/sharing/frame.js" "$rt/cfg/sharing/"
log=$(env -i HOME="$HOME" PATH="$PATH" XDG_RUNTIME_DIR="$rt" QT_QPA_PLATFORM=offscreen \
    timeout 30 "$qs" -p "$rt/cfg/shell.qml" 2>&1) || true
grep -E "SHARE|ERROR|TypeError|ReferenceError|SyntaxError" <<<"$log" | sed 's/.*SHARE/SHARE/'
grep -q "SHARE OK" <<<"$log"
