#!/usr/bin/env bash
# Runs the game overlay's pure JS tests (gamestreams.js, gameformat.js)
# in qs, off-screen and isolated (no Wayland, PipeWire, D-Bus or daemon).
# nix develop -c tools/game-test/run.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
shell=$here/../../shell/modules
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "run.sh: qs not found (run in nix develop or set QS)" >&2
    exit 1
}
rt=$(mktemp -d "${TMPDIR:-/tmp}/spectra-game.XXXXXX")
trap 'rm -r "$rt"' EXIT
mkdir -p "$rt/cfg/stats" "$rt/cfg/media"
cp "$here/shell.qml" "$rt/cfg/"
cp "$shell/stats/gamestreams.js" "$shell/stats/gameformat.js" "$rt/cfg/stats/"
cp "$shell/media/streams.js" "$rt/cfg/media/"
log=$(env -i HOME="$HOME" PATH="$PATH" XDG_RUNTIME_DIR="$rt" QT_QPA_PLATFORM=offscreen \
    timeout 30 "$qs" -p "$rt/cfg/shell.qml" 2>&1) || true
grep -E "GAME|ERROR|TypeError|ReferenceError|SyntaxError" <<<"$log" | sed 's/.*GAME/GAME/'
grep -q "GAME OK" <<<"$log"
