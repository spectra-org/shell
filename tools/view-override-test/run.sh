#!/usr/bin/env bash
# The view host (shell/platform/ViewSlot.qml) takes a design's own view
# (designs/<name>/views/<id>.qml) over the node's, passes the `arg` of
# `<id>:<arg>` and `monitor` to a view that declares them, and refuses a view
# that does not fit the slot. Off-screen qs on a copy of the shell, isolated (no Wayland, D-Bus or
# daemon). nix develop -c tools/view-override-test/run.sh [shell dir]
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
shell=${1:-$here/../../shell}
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "run.sh: qs not found (run in nix develop or set QS)" >&2
    exit 1
}
rt=$(mktemp -d "${TMPDIR:-/tmp}/spectra-viewoverride.XXXXXX")
trap 'chmod -R u+w "$rt"; rm -r "$rt"' EXIT
cp -rL "$shell" "$rt/shell"
cp -rL "$shell/../nodes" "$rt/nodes"
chmod -R u+w "$rt"
mkdir -p "$rt/shell/designs/probe/views"
cp "$here/clock.qml" "$rt/shell/designs/probe/views/clock.qml"
cp "$here/probe.qml" "$rt/shell/probe.qml"
log=$(env -i HOME="$HOME" PATH="$PATH" XDG_RUNTIME_DIR="$rt" QT_QPA_PLATFORM=offscreen \
    SPECTRA_SOCKET="$rt/none.sock" QML_IMPORT_PATH="$rt/shell/modules/plugins/import:$rt/shell/contracts/import:$rt/shell/designs/import" timeout 30 "$qs" -p "$rt/shell/probe.qml" 2>&1) || true
grep -E "VIEWOVERRIDE|ERROR|TypeError|ReferenceError|SyntaxError|Could not set|non-existent" <<<"$log" | sed 's/.*VIEWOVERRIDE/VIEWOVERRIDE/'
grep -q "VIEWOVERRIDE OK" <<<"$log" && ! grep -qE "TypeError|ReferenceError|non-existent property" <<<"$log"
