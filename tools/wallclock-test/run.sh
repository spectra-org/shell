#!/usr/bin/env bash
# The shell's time source catches up after a sleep: a faked wall clock jumps
# while WallClock's timer runs. Off-screen qs, isolated (no Wayland, Hyprland
# or daemon). nix develop -c tools/wallclock-test/run.sh
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
qs=${QS:-$(command -v qs || true)}
[ -n "$qs" ] || {
    echo "run.sh: qs not found (run in nix develop or set QS)" >&2
    exit 1
}
rt=$(mktemp -d "${TMPDIR:-/tmp}/spectra-wallclock.XXXXXX")
trap 'rm -r "$rt"' EXIT
mkdir "$rt/cfg"
cp "$here/shell.qml" "$here/../../shell/core/WallClock.qml" "$rt/cfg/"
log=$(env -i HOME="$HOME" PATH="$PATH" XDG_RUNTIME_DIR="$rt" QT_QPA_PLATFORM=offscreen \
    timeout 30 "$qs" -p "$rt/cfg/shell.qml" 2>&1) || true
grep -E "WALLCLOCK|ERROR|TypeError|ReferenceError|SyntaxError" <<<"$log" | sed 's/.*WALLCLOCK/WALLCLOCK/'
grep -q "WALLCLOCK OK" <<<"$log"
