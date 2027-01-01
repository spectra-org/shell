#!/usr/bin/env bash
# The privacy node (privacy@1) in a real shell, on the live harness
# (tools/lib/live.sh): a PRIVATE PipeWire with null nodes only (a Microphone
# among them) and a fake NetworkManager so every node runs. Checks a
# recording app (an input stream node on the private PipeWire) in privacy@1
# and the bar's mic glyph, its click (the block mutes the private source),
# `spectra mode sharing on` (the chip in the privacy pill, the marks per
# monitor), a group shown and hidden again (`spectra privacy show|hide`), the
# started/stopped events and `spectra graph`. Screenshots and logs land in
# the out dir.
#   nix develop -c tools/privacy-live-test/run.sh [out dir under /tmp/claude-$UID]
# PRIVACY_SHELL_DIR: another shell tree (default this one's shell/). Needs
# what tools/audio-live-test needs, plus pw-cli, pw-link and pw-dump. No flake
# check: run it after touching nodes/privacy, the share chip or the mic block.
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
. "$here/../lib/live.sh"
LIVE_TOOLS=(pipewire wpctl:wireplumber wireplumber pw-cli:pipewire)
live_init privacy-live PRIVACY "$0" "$@"

live_pipewire
fake=$(live_example FAKE_RADIOS fake-radios spectra-radios)
"$fake" >"$rt/fake.log" 2>&1 &

live_hypr
live_bar '"privacy", "workspaces", "spacer", "clock"'
sound_config "$SPECTRA_CONFIG"
live_shell
live_pointer
live_keyboard
live_bar_on_left
. "$here/scenario.sh"
scenario
live_finish
