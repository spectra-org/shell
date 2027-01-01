# shellcheck shell=bash
# The steps of run.sh; coordinates for 1920x1080, the bar on the left with
# entries = ["audio", "status", "spacer"] (the audio glyph at 24,25, first in
# the status pill; the mixer's Speakers row at 131,55, Headphones at 142,87,
# the output mute button at 84,127, its slider from x 112 to 303 at y 128,
# the mic mute button at 84,244). [bar.audio] step = 0.05 (sound_config);
# the private PipeWire starts with Speakers at 45 %.

layer_up() { hc layers -j | grep -q "\"$1\""; }
popout_up() { layer_up spectra-bar-popout; }
# The sink's volume and mute: "0.45" or "0.45 MUTED".
#   vol <node: @DEFAULT_AUDIO_SINK@ | id>
vol() { pw wpctl get-volume "$1" 2>/dev/null | awk '{ print $2 ($3 == "[MUTED]" ? " MUTED" : "") }'; }
default_sink() { pw pw-metadata -n default 0 default.audio.sink 2>/dev/null | tr -d " " | sed -n 's/.*"name":"\([^"]*\)".*/\1/p'; }
# The audio item as the bar gets it (indicator@1's snapshot).
item() {
    timeout 1 "$bin" graph watch indicator@1 >"$rt/indicator.jsonl" 2>/dev/null || true
    head -1 "$rt/indicator.jsonl" | python3 -c '
import json, sys
it = json.loads(sys.stdin.readline())["state"]["audio"]["items"][0]
print(it["icon"], it["tone"], it["label"], ",".join(c["label"] + ("*" if c["active"] else "") for c in it["choices"]))
'
}
# expect <what> <got> <wanted>
expect() {
    if [ "$2" = "$3" ]; then ok "$1: $2"; else bad "$1: got '$2', wanted '$3'"; fi
}

scenario() {
    local v
    shot start
    "$bin" graph >"$out/graph.txt" 2>&1
    pw wpctl status >"$out/wpctl-start.txt" 2>&1

    # 1. The item, published by the audio node.
    expect "item at start" "$(item)" "speaker active 45 Speakers*,Headphones"

    # 2. The wheel (hover opens the mixer meanwhile), up two notches, down one.
    ptr_glide 24 25 300
    sleep 1.5
    ptr_scroll -2
    sleep 1
    expect "wheel up" "$(vol 29)" "0.55"
    ptr_scroll 1
    sleep 1
    expect "wheel down" "$(vol 29)" "0.50"
    expect "item follows the wheel" "$(item)" "speaker active 50 Speakers*,Headphones"

    # Middle click mutes, again unmutes.
    ptr_click middle
    sleep 1
    expect "middle click mutes" "$(vol 29)" "0.50 MUTED"
    expect "item muted" "$(item)" "volume_off urgent 50 Speakers*,Headphones"
    shot muted
    ptr_click middle
    sleep 1
    expect "middle click unmutes" "$(vol 29)" "0.50"

    # A click switches to the next output and back.
    ptr_click
    sleep 1.5
    expect "click: next output" "$(default_sink)" "demo-headphones"
    expect "item on headphones" "$(item)" "headphones active 100 Speakers,Headphones*"
    ptr_click
    sleep 1.5
    expect "click: back to speakers" "$(default_sink)" "demo-speakers"
    ptr_away
    sleep 1.5
    popout_up && bad "pointer away: the mixer stayed open"

    # 3. The volume keys (globals on the nested Hyprland) and the OSD.
    hc dispatch 'hl.dsp.global("spectra:volume_up")' >/dev/null
    sleep 0.4
    layer_up spectra-osd && ok "volume_up: the OSD shows" || bad "volume_up: no OSD"
    shot osd-volume
    sleep 0.6
    expect "volume_up" "$(vol 29)" "0.55"
    hc dispatch 'hl.dsp.global("spectra:volume_down")' >/dev/null
    hc dispatch 'hl.dsp.global("spectra:volume_down")' >/dev/null
    sleep 1
    expect "volume_down twice" "$(vol 29)" "0.45"
    hc dispatch 'hl.dsp.global("spectra:volume_mute")' >/dev/null
    sleep 1
    expect "volume_mute" "$(vol 29)" "0.45 MUTED"
    # A step unmutes.
    hc dispatch 'hl.dsp.global("spectra:volume_up")' >/dev/null
    sleep 1
    expect "volume_up unmutes" "$(vol 29)" "0.50"
    hc dispatch 'hl.dsp.global("spectra:mic_mute")' >/dev/null
    sleep 1
    expect "mic_mute" "$(vol 31)" "0.70 MUTED"
    hc dispatch 'hl.dsp.global("spectra:mic_mute")' >/dev/null
    sleep 3

    # The OSD's volume ring (level@1), brought up by a key: wheel and click.
    hc dispatch 'hl.dsp.global("spectra:volume_up")' >/dev/null
    sleep 0.6
    ptr_glide 1880 540 200
    sleep 0.5
    ptr_scroll -1
    sleep 1
    expect "OSD wheel up" "$(vol 29)" "0.60"
    ptr_click
    sleep 1
    expect "OSD click mutes" "$(vol 29)" "0.60 MUTED"
    ptr_click
    sleep 1
    ptr_scroll 1
    sleep 1
    expect "OSD unmute and wheel down" "$(vol 29)" "0.55"
    # Back to the volume the next steps expect.
    hc dispatch 'hl.dsp.global("spectra:volume_down")' >/dev/null
    ptr_away
    sleep 3.5
    layer_up spectra-osd && bad "the OSD stays after the pointer left"
    # A change from outside (another tool) shows it too.
    pw wpctl set-volume 29 0.45
    sleep 0.6
    layer_up spectra-osd && ok "another tool's change: the OSD shows" || bad "another tool's change: no OSD"
    pw wpctl set-volume 29 0.50
    sleep 3.5

    # 4. The mixer, opened by hover: pick Headphones, mute, a slider click,
    # the mic's mute; it must stay open throughout.
    mixer hover
    # Pinned by a right click.
    ptr_glide 24 25 300
    sleep 0.5
    ptr_click right
    sleep 1.5
    popout_up || bad "right click: the mixer did not open"
    ptr_glide 140 30 300
    ptr_glide 131 55 300
    sleep 0.5
    ptr_click
    sleep 1.5
    popout_up || bad "pinned: the mixer closed when Speakers was picked"
    expect "pinned: pick Speakers" "$(default_sink)" "demo-speakers"
    wtype -k Escape
    ptr_away
    sleep 1.5
    popout_up && bad "pinned: Esc did not close the mixer"

    # 5. The graph.
    "$bin" graph >"$out/graph-end.txt" 2>&1
    v=$(awk '$2 ~ /^(qs|daemon)$/ { print $1 "=" $3 }' "$out/graph-end.txt" | sort | tr '\n' ' ')
    expect "graph nodes" "$v" "audio=running bluetooth=running brightness=running modes=running network=running pairing=running power=running privacy=running radios=running shell=running tray=running weather=running workspaces=running "
    if grep -qi 'absent\|unserved\|nobody' "$out/graph-end.txt"; then
        bad "graph: $(grep -i 'absent\|unserved\|nobody' "$out/graph-end.txt" | head -3)"
    else
        ok "graph: every contract live, no need unserved"
    fi
    grep -E '^ *level@1 ' "$out/graph-end.txt" | grep -q live && ok "graph: level@1 live" || bad "graph: level@1 is not live"
    grep -E '^  (audio|indicator|level|network|radios)@1' "$out/graph-end.txt" || true
}

#   mixer <name of the run>
mixer() {
    local v
    ptr_glide 24 25 300
    sleep 2
    popout_up || bad "$1: the mixer did not open"
    ptr_glide 140 30 300
    ptr_glide 142 87 400
    sleep 0.5
    ptr_click
    sleep 1.5
    popout_up || bad "$1: the mixer closed when Headphones was picked"
    expect "$1: pick Headphones" "$(default_sink)" "demo-headphones"
    shot "$1-headphones"
    ptr_glide 84 127 300
    sleep 0.3
    ptr_click
    sleep 1
    popout_up || bad "$1: the mixer closed on mute"
    expect "$1: mute button" "$(vol 30)" "1.00 MUTED"
    ptr_click
    sleep 1
    expect "$1: unmute button" "$(vol 30)" "1.00"
    # The slider's middle: about half.
    ptr_glide 207 128 300
    sleep 0.3
    ptr_click
    sleep 1
    popout_up || bad "$1: the mixer closed on a slider click"
    v=$(vol 30)
    if awk -v v="$v" 'BEGIN { exit !(v + 0 > 0.4 && v + 0 < 0.6) }'; then ok "$1: slider click: $v"; else bad "$1: slider click: $v, wanted about 0.50"; fi
    ptr_glide 84 244 300
    sleep 0.3
    ptr_click
    sleep 1
    expect "$1: mic mute button" "$(vol 31)" "0.70 MUTED"
    ptr_click
    sleep 1
    shot "$1-end"
    popout_up || bad "$1: the mixer closed while used"
    ptr_away
    sleep 1.5
    popout_up && bad "$1: the mixer stayed open after the pointer left"
    true
}
