#!/usr/bin/env bash
# Runs the privacy tests (mic.js, the node's changes.js, the bar's privacy
# view in a hidden slot) in qs, off-screen in tools/sandbox (private runtime
# dir and D-Bus, no Wayland, PipeWire or daemon), on a copy of the shell.
# nix develop -c tools/privacy-test/run.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../lib/sandbox.sh"
sandbox_reexec "$0" "$@"
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "run.sh: qs not found (run in nix develop or set QS)" >&2
    exit 1
}
rt=$(mktemp -d "${TMPDIR:-/tmp}/spectra-privacy.XXXXXX")
trap 'chmod -R u+w "$rt"; rm -r "$rt"' EXIT
cp -rL "$here/../../shell" "$rt/shell"
cp -rL "$here/../../nodes" "$rt/nodes"
chmod -R u+w "$rt"
cp "$here/shell.qml" "$rt/shell/privacy-probe.qml"
# qs loads nothing outside the shell dir.
cp "$rt/nodes/privacy/changes.js" "$rt/shell/privacy-changes.js"
log=$(QT_QPA_PLATFORM=offscreen SPECTRA_SOCKET="$rt/none.sock" SPECTRA_NODES="$rt/nodes" \
    QML_IMPORT_PATH="$rt/shell/modules/plugins/import:$rt/shell/contracts/import:$rt/shell/designs/import" \
    timeout 30 "$qs" -p "$rt/shell/privacy-probe.qml" 2>&1) || true
grep -E "PRIVACY|ERROR|TypeError|ReferenceError|SyntaxError|non-existent" <<<"$log" | sed 's/.*PRIVACY/PRIVACY/'
grep -q "PRIVACY OK" <<<"$log" && ! grep -qE "TypeError|ReferenceError|non-existent property" <<<"$log"
