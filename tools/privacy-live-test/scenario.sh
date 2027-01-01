# shellcheck shell=bash
# The steps of run.sh; 1920x1080, the bar on the left with entries =
# ["privacy", "workspaces", "spacer", "clock"]: the privacy pill first (its
# one glyph, the mic, at 24,25 while nothing else shows).

layer_up() { hc layers -j | grep -q "\"$1\""; }
# privacy@1 as the shell gets it, one line:
# "sharing=<b> shown=<b> mic=<apps> blocked=<b> hidden=<names> marks=<monitor:mark:ids>"
state() {
    timeout 1 "$bin" graph watch privacy@1 >"$rt/privacy.jsonl" 2>/dev/null || true
    head -1 "$rt/privacy.jsonl" | jq -r '.state | "sharing=\(.sharing) shown=\(.shown) mic=\(.micApps | join(",")) blocked=\(.micBlocked) hidden=\(.hidden | join(",")) marks=\([.marks[] | "\(.monitor):\(.mark):\(.ids | join(","))"] | join(" "))"'
}
# The microphone's mute on the private PipeWire: "muted" or "open".
mic() { pw wpctl get-volume "$mic_id" 2>/dev/null | awk '{ print $3 == "[MUTED]" ? "muted" : "open" }'; }
# expect <what> <got> <wanted>
expect() {
    if [ "$2" = "$3" ]; then ok "$1: $2"; else bad "$1: got '$2', wanted '$3'"; fi
}
# expect_in <what> <got> <wanted part>
expect_in() {
    case $2 in *"$3"*) ok "$1: $2" ;; *) bad "$1: got '$2', wanted '$3' in it" ;; esac
}

scenario() {
    local v rec ev ch
    mic_id=$(pw wpctl status 2>/dev/null | sed -n 's/^[^0-9]*\([0-9]\+\)\. Microphone.*/\1/p' | head -1)
    "$bin" graph watch privacy@1 >"$rt/events.jsonl" 2>/dev/null &
    ev=$!
    shot start

    # 1. Idle: nothing recorded, no share.
    expect "idle" "$(state)" "sharing=false shown=false mic= blocked=false hidden= marks="

    # 2. A recording app on the private PipeWire: an input stream node (the
    # demo profile has no linking policy and its null microphone no ports, so
    # a null node with the stream's class, linked to the speakers' monitor
    # by hand: an active link, as a recording app gets). privacy@1 and the glyph.
    pw pw-cli create-node adapter '{ factory.name = support.null-audio-sink node.name = privacy-rec media.class = Stream/Input/Audio application.name = Recorder audio.position = [ FL FR ] adapter.auto-port-config = { mode = dsp monitor = false position = preserve } object.linger = true }' >"$out/pw-cli.txt" 2>&1
    sleep 1
    pw pw-link -i >>"$out/pw-cli.txt" 2>&1 || true
    for ch in FL FR; do
        pw pw-link "demo-speakers:monitor_$ch" "privacy-rec:input_$ch" >>"$out/pw-link.txt" 2>&1 || bad "pw-link $ch failed"
    done
    sleep 2
    pw pw-link -l >"$out/links-recording.txt" 2>&1 || true
    expect "recording" "$(state)" "sharing=false shown=false mic=Recorder blocked=false hidden= marks="
    shot mic

    # The mic glyph's left click blocks: every source muted.
    ptr_glide 24 25 300
    sleep 1
    ptr_click
    sleep 1.5
    expect "click blocks" "$(mic)" "muted"
    expect_in "blocked in privacy@1" "$(state)" "blocked=true"
    shot blocked
    ptr_click
    sleep 1.5
    expect "click allows" "$(mic)" "open"
    ptr_away

    # 3. The sharing mode: the chip in the privacy pill, the marks per monitor.
    "$bin" mode sharing on >/dev/null
    sleep 4
    v=$(state)
    expect_in "sharing on" "$v" "sharing=true"
    expect_in "marks per monitor" "$v" "marks=WAYLAND-1:encase:"
    expect_in "music hidden" "$v" "music"
    shot sharing

    # A group switch: music shown for this share (the chip's dot yellow),
    # then hidden again.
    "$bin" privacy show music >/dev/null || bad "spectra privacy show music failed"
    sleep 1.5
    v=$(state)
    expect_in "music shown: dot" "$v" "shown=true"
    case $v in *music*) bad "music still hidden: $v" ;; *) ok "music left hidden" ;; esac
    shot music-shown
    "$bin" privacy hide music >/dev/null || bad "spectra privacy hide music failed"
    sleep 1.5
    expect_in "music hidden again" "$(state)" "shown=false"

    "$bin" mode sharing auto >/dev/null
    rec=$(pw pw-dump 2>/dev/null | jq -r '.[] | select(.info.props."node.name"? == "privacy-rec") | .id')
    pw pw-cli destroy "$rec" >/dev/null || bad "the recorder did not go"
    sleep 4
    expect "back to idle" "$(state)" "sharing=false shown=false mic= blocked=false hidden= marks="
    kill "$ev"
    wait "$ev" 2>/dev/null || true
    cp "$rt/events.jsonl" "$out/"

    # 4. The events (started/stopped) went out.
    for e in "started share" "started mic" "stopped share" "stopped mic"; do
        if jq -r 'select(.type == "event") | "\(.name) \(.data.what)"' "$rt/events.jsonl" 2>/dev/null | grep -qx "$e"; then
            ok "event $e"
        else
            bad "no event $e"
        fi
    done

    # 5. The graph.
    "$bin" graph >"$out/graph-end.txt" 2>&1
    v=$(awk '$1 == "privacy" { print $1 "=" $3 }' "$out/graph-end.txt")
    expect "graph: privacy node" "$v" "privacy=running"
    if grep -qi 'absent\|unserved\|nobody' "$out/graph-end.txt"; then
        bad "graph: $(grep -i 'absent\|unserved\|nobody' "$out/graph-end.txt" | head -3)"
    else
        ok "graph: every contract live, no need unserved"
    fi
}
