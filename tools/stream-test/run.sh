#!/usr/bin/env bash
# Runs the MPRIS player -> PipeWire stream matching tests in qs,
# off-screen and isolated (no Wayland, PipeWire, D-Bus or daemon).
# nix develop -c tools/stream-test/run.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "run.sh: qs not found (run in nix develop or set QS)" >&2
    exit 1
}
rt=$(mktemp -d "${TMPDIR:-/tmp}/spectra-streams.XXXXXX")
trap 'rm -r "$rt"' EXIT
mkdir "$rt/cfg"
cp "$here/shell.qml" "$here/../../shell/modules/media/streams.js" "$rt/cfg/"
log=$(env -i HOME="$HOME" PATH="$PATH" XDG_RUNTIME_DIR="$rt" QT_QPA_PLATFORM=offscreen \
    timeout 30 "$qs" -p "$rt/cfg/shell.qml" 2>&1) || true
grep -E "STREAMS|ERROR|TypeError|ReferenceError|SyntaxError" <<<"$log" | sed 's/.*STREAMS/STREAMS/'
grep -q "STREAMS OK" <<<"$log"
