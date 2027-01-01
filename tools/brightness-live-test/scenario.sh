# shellcheck shell=bash
# The steps of run.sh. One output (WAYLAND-1, DDC) first, where the virtual
# pointer's coordinates are the output's; then eDP-1 (the panel) is added.
# The keyboard backlight starts at 1 of 2, the monitor at 60 %, the panel at
# 50 %; a step is 5 %.

layer_up() { hc layers -j | grep -q "\"$1\""; }
# brightness@1's state: "DP-1=60 eDP-1=50 kbd=1/2".
state() {
    timeout 1 "$bin" graph watch brightness@1 >"$rt/brightness.jsonl" 2>/dev/null || true
    head -1 "$rt/brightness.jsonl" | python3 -c '
import json, sys
s = json.loads(sys.stdin.readline())["state"]
k = s["keyboard"]
print(" ".join("%s=%d" % (m["name"], m["percent"]) for m in s["monitors"]), "kbd=%d/%d" % (k["level"], k["max"]))
'
}
# expect <what> <got> <wanted>
expect() {
    if [ "$2" = "$3" ]; then ok "$1: $2"; else bad "$1: got '$2', wanted '$3'"; fi
}
key() { hc dispatch "hl.dsp.global(\"$1\")" >/dev/null; }
# What logind was last asked to write.
login() { sed -n 's/^fake-radios: SetBrightness //p' "$rt/fake.log" | tail -1; }
ddc() { cat "$rt/ddc.value"; }
# The key's OSD shows, then hides again.
osd() {
    sleep 0.6
    if layer_up spectra-osd; then ok "$1: the OSD shows"; else bad "$1: no OSD"; fi
    shot "$1"
    sleep 3
}

scenario() {
    shot start
    "$bin" graph >"$out/graph.txt" 2>&1
    expect "state at start" "$(state)" "WAYLAND-1=60 kbd=1/2"
    layer_up spectra-osd && bad "the OSD shows at start"

    # 1. The brightness keys on the DDC monitor.
    key spectra:brightness_up
    osd ddc-up
    expect "brightness_up" "$(ddc)" "65"
    key spectra:brightness_down
    key spectra:brightness_down
    sleep 1.5
    expect "brightness_down twice" "$(ddc)" "55"
    expect "state follows" "$(state)" "WAYLAND-1=55 kbd=1/2"
    sleep 2
    key caelestia:brightnessUp
    sleep 1.5
    expect "caelestia:brightnessUp" "$(ddc)" "60"
    sleep 2

    # 2. The keyboard backlight keys, through logind.
    key spectra:kbd_brightness_up
    osd kbd-up
    expect "kbd_brightness_up" "$(login)" "leds tpacpi::kbd_backlight 2"
    key spectra:kbd_brightness_down
    sleep 1
    expect "kbd_brightness_down" "$(login)" "leds tpacpi::kbd_backlight 1"
    expect "kbd state" "$(state)" "WAYLAND-1=60 kbd=1/2"
    sleep 3

    # The OSD's rings (brought up by a key): the wheel on them.
    key spectra:brightness_up
    sleep 0.6
    ptr_glide 1880 508 200
    sleep 0.5
    ptr_scroll -1
    sleep 1.5
    expect "wheel on the brightness ring" "$(ddc)" "70"
    ptr_glide 1880 572 200
    sleep 0.5
    ptr_scroll -1
    sleep 1
    expect "wheel on the keyboard ring" "$(login)" "leds tpacpi::kbd_backlight 2"
    shot osd-wheel
    ptr_scroll 1
    sleep 1
    expect "wheel back" "$(login)" "leds tpacpi::kbd_backlight 1"
    ptr_away
    sleep 3.5
    layer_up spectra-osd && bad "the OSD stays after the pointer left"

    # 3. The CLI (protocol v1) still reaches the module.
    "$bin" brightness set 40
    sleep 1.5
    expect "spectra brightness set 40" "$(ddc)" "40"
    expect "state after the CLI" "$(state)" "WAYLAND-1=40 kbd=1/2"

    # 4. The panel appears: keys on it go through logind, another tool's
    # write shows.
    hc output create headless eDP-1 >"$rt/output.log" 2>&1
    sleep 5
    expect "panel added" "$(state)" "WAYLAND-1=40 eDP-1=50 kbd=1/2"
    hc dispatch 'hl.dsp.focus({ monitor = "eDP-1" })' >/dev/null
    sleep 1
    key spectra:brightness_up
    osd panel-up
    expect "brightness_up on the panel" "$(login)" "backlight intel_backlight 13200"
    expect "panel state" "$(state)" "WAYLAND-1=40 eDP-1=55 kbd=1/2"
    expect "the external monitor kept" "$(ddc)" "40"
    echo 6000 >"$panel/actual_brightness"
    echo 6000 >"$panel/brightness"
    osd panel-other-tool
    expect "another tool's write" "$(state)" "WAYLAND-1=40 eDP-1=25 kbd=1/2"

    # 5. The graph.
    "$bin" graph >"$out/graph-end.txt" 2>&1
    if grep -qE '^ *brightness +daemon +running' "$out/graph-end.txt"; then
        ok "graph: the brightness node runs"
    else
        bad "graph: the brightness node is not running"
    fi
    if grep -E '^ *brightness@1 ' "$out/graph-end.txt" | grep -q live; then
        ok "graph: brightness@1 live"
    else
        bad "graph: brightness@1 is not live"
    fi
    if grep -E '^ *level@1 ' "$out/graph-end.txt" | grep -q live; then
        ok "graph: level@1 live"
    else
        bad "graph: level@1 is not live"
    fi
    if grep -qi 'absent\|unserved\|nobody' "$out/graph-end.txt"; then
        bad "graph: $(grep -i 'absent\|unserved\|nobody' "$out/graph-end.txt" | head -3)"
    else
        ok "graph: no need unserved"
    fi
    grep -q brightnessctl "$rt/ddc.log" && bad "brightnessctl was run: logind was refused"
    true
}
