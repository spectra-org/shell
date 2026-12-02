#!/usr/bin/env bash
# Runs the privacy entry tests (mic.js, chips in a hidden bar slot) in qs,
# off-screen in tools/sandbox (private runtime dir and D-Bus, no Wayland,
# PipeWire or daemon).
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
log=$(QT_QPA_PLATFORM=offscreen timeout 30 "$qs" -p "$here/shell.qml" 2>&1) || true
grep -E "PRIVACY|ERROR|TypeError|ReferenceError|SyntaxError" <<<"$log" | sed 's/.*PRIVACY/PRIVACY/'
grep -q "PRIVACY OK" <<<"$log"
