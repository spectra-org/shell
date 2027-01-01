#!/usr/bin/env bash
# The modes node (198) in a real shell, on the live harness
# (tools/lib/live.sh). Checks that `spectra mode gaming on|off|auto` and
# `sharing on|off` show in modes@1 and change the bar's pill, that the share
# chip in the pill opens its card, that a privacy entry's chip is not
# repeated, and `spectra graph`. Screenshots and logs land in the out dir.
#   nix develop -c tools/modes-live-test/run.sh [out dir under /tmp/claude-$UID]
# MODES_SHELL_DIR: another shell tree. Needs what tools/wifi-live-test needs.
# No flake check (a render node, user namespaces): run it after touching
# nodes/modes or the mode engine.
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
. "$here/../lib/live.sh"
live_init modes-live MODES "$0" "$@"

live_hypr
# The pill alone at the bar's bottom.
live_bar '"spacer", "modes"'
live_shell
live_pointer
. "$here/scenario.sh"
scenario
expect_no_qml_errors
live_finish
