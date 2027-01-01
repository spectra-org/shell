#!/usr/bin/env bash
# The app entries as views (198: nodes/home, nodes/connect, nodes/nextcloud)
# in a real shell, on the live harness (tools/lib/live.sh). A probe node feeds
# the three made-up data (no app service, no server). Checks that each entry
# opens its popout view on hover, closes on Esc once clicked and stays on a
# click, that the launcher's device row opens the connect menu, and `spectra
# graph`. Screenshots and logs land in the out dir.
#   nix develop -c tools/app-entries-test/run.sh [out dir under /tmp/claude-$UID]
# APPS_SHELL_DIR: another shell tree. Needs what tools/wifi-live-test needs.
# No flake check (a render node, user namespaces): run it after touching these
# nodes or their entries.
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
. "$here/../lib/live.sh"
live_init app-entries APPS "$0" "$@"

live_hypr
mkdir -p "$rt/nodes/probe"
printf 'name = "probe"\nprocess = "qs"\nalways = true\n' >"$rt/nodes/probe/node.toml"
cp "$here/Probe.qml" "$rt/nodes/probe/Node.qml"
for f in FakeHome FakeConnect; do
    sed '/^pragma Singleton$/d' "$repo/tools/gallery/pages/$f.qml" >"$rt/nodes/probe/$f.qml"
done
live_bar '"spacer", "home", "nextcloud", "connect"'
LIVE_SETTLE=5 live_shell "$rt/nodes"
live_pointer
live_keyboard
. "$here/scenario.sh"
scenario
expect_no_qml_errors
live_finish
