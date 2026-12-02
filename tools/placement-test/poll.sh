#!/usr/bin/env bash
# How often Placement asks Hyprland, and that widgets still follow: the real
# Placement.qml in qs (off-screen, two screens A and B) against a fake
# Hyprland (fake_hypr.py) in tools/sandbox. Prints requests per phase.
#   nix develop -c tools/placement-test/poll.sh [phase seconds, default 10]
# PLACEMENT_DIR=<dir> measures another copy of the module (e.g. master's).
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../lib/sandbox.sh"
sandbox_reexec "$0" "$@"

phase=${1:-10}
src=${PLACEMENT_DIR:-$here/../../shell/modules/placement}
rt=$XDG_RUNTIME_DIR
mkdir -p "$rt/cfg/placement" "$rt/hypr/fake"
cp "$here/poll.qml" "$rt/cfg/shell.qml"
cp "$src"/{Placement.qml,placement.js,qmldir} "$rt/cfg/placement/"
cat >"$rt/screens.json" <<EOF
{"screens": [
 {"name": "A", "x": 0, "y": 0, "width": 1920, "height": 1080, "logicalDpi": 96, "logicalBaseDpi": 96, "dpr": 1},
 {"name": "B", "x": 1920, "y": 0, "width": 1920, "height": 1080, "logicalDpi": 96, "logicalBaseDpi": 96, "dpr": 1}
]}
EOF
python3 "$here/fake_hypr.py" "$rt/hypr/fake" "$rt/qs.log" "$phase" &
fake=$!
for _ in $(seq 50); do
    [ -S "$rt/hypr/fake/.socket2.sock" ] && break
    sleep 0.1
done
env -u WAYLAND_DISPLAY -u DISPLAY HYPRLAND_INSTANCE_SIGNATURE=fake SPECTRA_PLACEMENT_DEBUG=1 \
    QT_QPA_PLATFORM="offscreen:configfile=$rt/screens.json" \
    qs -p "$rt/cfg/shell.qml" >"$rt/qs.log" 2>&1 &
qs=$!
status=0
wait "$fake" || status=$?
kill "$qs" 2>/dev/null || true
grep -E "ERROR|TypeError|ReferenceError" "$rt/qs.log" || true
exit "$status"
