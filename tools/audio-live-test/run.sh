#!/usr/bin/env bash
# The audio node (197) in a real shell, on the live harness
# (tools/lib/live.sh): a PRIVATE PipeWire and WirePlumber with null nodes
# only (tools/demo/sound.sh: Speakers, Headphones, a Microphone; the jail has
# no /dev/snd) and a fake NetworkManager (fake-radios) so the network nodes
# run too. Checks the bar's audio item (indicator@1), its wheel and middle
# click, the volume keys (the globals, on the nested Hyprland) and the OSD,
# the mixer popout (stays open while used, switches the output, mutes) and
# `spectra graph`. Every volume, mute and default is read back from the
# private PipeWire (wpctl, pw-metadata). Screenshots and logs land in the out
# dir.
#   nix develop -c tools/audio-live-test/run.sh [out dir under /tmp/claude-$UID]
# AUDIO_SHELL_DIR: another shell tree (default this one's shell/).
# Needs what tools/wifi-live-test needs, plus pipewire, wireplumber, wpctl
# and pw-metadata. No flake check (a render node, user namespaces): run it
# after touching nodes/audio, the bar's indicators or the OSD.
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
. "$here/../lib/live.sh"
LIVE_TOOLS=(pipewire wpctl:wireplumber wireplumber)
live_init audio-live AUDIO "$0" "$@"

live_pipewire
# The demo profile has no default-node policy (among null nodes it does not
# follow a chosen default), so this plays its apply hook: a new
# default.configured.* (what Spectra writes, Pipewire.preferredDefault*)
# becomes the default.
pw pw-metadata -m -n default 0 2>/dev/null | while read -r line; do
    case $line in
    *"key:'default.configured.audio."*)
        k=${line#*key:\'default.configured.} k=${k%%\'*}
        v=${line#*value:\'} v=${v%\' type*}
        pw-metadata -n default 0 "default.$k" "$v" Spa:String:JSON >/dev/null 2>&1
        ;;
    esac
done &
sleep 0.5
for key in audio.sink:demo-speakers audio.source:demo-microphone; do
    pw pw-metadata -n default 0 "default.configured.${key%%:*}" "{ \"name\": \"${key#*:}\" }" Spa:String:JSON >/dev/null
done
sleep 0.5
pw wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.45
pw wpctl set-volume @DEFAULT_AUDIO_SOURCE@ 0.7

fake=$(live_example FAKE_RADIOS fake-radios spectra-radios)
"$fake" >"$rt/fake.log" 2>&1 &

live_hypr
live_bar '"audio", "status", "spacer"'
sound_config "$SPECTRA_CONFIG"
live_shell
live_pointer
live_keyboard
live_bar_on_left
. "$here/scenario.sh"
scenario
live_finish
