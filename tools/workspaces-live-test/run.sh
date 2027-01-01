#!/usr/bin/env bash
# The workspaces node (198) in a real shell, on the live harness
# (tools/lib/live.sh). Checks workspaces@1 as the bar gets it, switching
# workspaces with hyprctl, clicking and scrolling the bar's workspaces, a
# special workspace (opened with hyprctl, closed from the bar), a window's
# app and glyph but never its title, `spectra graph`, and the delay the
# router adds to a workspace switch (a probe node in the same qs times the
# state against Quickshell's own monitor binding, today's path). Screenshots
# and logs land in the out dir.
#   nix develop -c tools/workspaces-live-test/run.sh [out dir under /tmp/claude-$UID]
# WS_SHELL_DIR: another shell tree (default this one's shell/).
# Needs what tools/wifi-live-test needs (WS_HYPRLAND), plus foot. No flake
# check (a render node, user namespaces): run it after touching
# nodes/workspaces.
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
. "$here/../lib/live.sh"
LIVE_TOOLS=(foot)
live_init ws-live WS "$0" "$@"

live_hypr
. "$here/probe.sh"
live_bar '"workspaces", "spacer", "clock"'
live_shell "$rt/nodes"
live_pointer
live_keyboard
. "$here/scenario.sh"
scenario
live_finish
