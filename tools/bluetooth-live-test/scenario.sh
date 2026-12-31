# shellcheck shell=bash
# The steps of run.sh; coordinates for 1920x1080, the bar on the left with
# entries = ["bluetooth", "spacer"] (the glyph at 24,25). The popout's rows:
# the switch at 332,28, the first paired device's button at 332,78, a new
# device's Pair at 322,142 below one paired device, 36 px per row (pair_y), the code card's
# Pair 100 px below its row's.

popout_up() { hc layers -j | grep -q '"spectra-bar-popout"'; }
# A contract's state now (its snapshot).
snap() {
    local l
    l=$(timeout 3 "$bin" graph watch "$1" 2>/dev/null | head -1) || true
    [ -n "$l" ] || l="{}"
    jq -c ".state" <<<"$l" 2>/dev/null || true
}
# expect <what> <contract> <jq filter on its state>
expect() {
    local s
    for _ in 1 2 3 4 5; do
        s=$(snap "$2")
        jq -e "$3" <<<"$s" >/dev/null && return 0
        sleep 0.5
    done
    bad "$1 ($2: $s)"
}
logged() { grep -q "$2" "$rt/fake.log" || bad "$1: the fake BlueZ logged no \"$2\""; }
device() { echo "(.paired + .found)[] | select(.name == \"$1\")"; }
# The y of a new device's Pair button: rows are 36 px, paired ones first.
pair_y() {
    local s i
    s=$(snap bluetooth@1)
    i=$(jq --arg n "$1" '(.paired | length) - 1 + ([.found[].name] | index($n))' <<<"$s")
    echo $((142 + 36 * i))
}

scenario() {
    expect "the bar item" indicator@1 '[.[].items[] | select(.id == "bluetooth")][0].icon == "bluetooth_connected"'

    # Opened by hover: the device list, discovery on.
    ptr_glide 24 25 300
    sleep 2
    popout_up || bad "hover: the popout did not open"
    shot hover
    expect "the device list" bluetooth@1 '.enabled and .discovering and ([.paired[].name] == ["WH-1000 Headphones"]) and ([.found[].name] | sort == ["Car Kit", "K380 Keyboard"])'
    logged hover "discovery on"

    # Disconnect, then connect the headphones.
    ptr_glide 120 30 300
    ptr_glide 332 78 300
    sleep 0.5
    ptr_click
    sleep 1
    logged disconnect "disconnect WH-1000 Headphones"
    expect disconnect bluetooth@1 "$(device "WH-1000 Headphones").connected == false"
    ptr_click
    sleep 1
    logged connect "connect WH-1000 Headphones"
    expect connect bluetooth@1 "$(device "WH-1000 Headphones").connected"

    # Pair the keyboard: the code to confirm, then Pair.
    local y
    y=$(pair_y "K380 Keyboard")
    ptr_glide 322 "$y" 300
    sleep 0.5
    ptr_click
    sleep 1.5
    expect "the code to confirm" pairing@1 '.pairing.step == "confirm" and .pairing.passkey == 482915'
    shot code
    popout_up || bad "pair: the popout closed"
    ptr_glide 318 $((y + 100)) 300
    sleep 0.5
    ptr_click
    sleep 2
    logged confirm "paired K380 Keyboard"
    expect "the keyboard paired" bluetooth@1 "$(device "K380 Keyboard") | .paired == null and .connected"
    expect "the pairing ended" pairing@1 '.pairing == null'

    # Pair the car kit: a PIN typed into the field, which has the keyboard
    # without a click (the popout pinned itself) and keeps its text while the
    # device list changes (a speaker comes in reach mid-PIN).
    y=$(pair_y "Car Kit")
    ptr_glide 322 "$y" 300
    sleep 0.5
    ptr_click
    sleep 1.5
    expect "the PIN asked" pairing@1 '.pairing.step == "pin"'
    ptr_away
    sleep 1
    popout_up || bad "pin: the popout closed when the pointer left"
    wtype -d 40 00
    sleep 2.5
    logged pin "a speaker came in reach"
    expect "a device mid-PIN" bluetooth@1 '[.found[].name] | index("Flip Speaker") != null'
    wtype -d 40 00
    sleep 0.5
    shot pin-typed
    wtype -k Return
    sleep 2
    logged pin "PIN for Car Kit right"
    logged pin "paired Car Kit"
    expect "the car kit paired" bluetooth@1 '[.paired[].name] | index("Car Kit") != null'
    shot paired
    wtype -k Escape
    sleep 1.5
    popout_up && bad "Esc did not close the popout"

    # Opened by a click: the power switch off and on again.
    ptr_glide 24 25 300
    sleep 1
    ptr_click
    sleep 1.5
    popout_up || bad "click: the popout did not open"
    ptr_glide 120 30 300
    ptr_glide 332 28 300
    sleep 0.5
    ptr_click
    sleep 1.5
    logged power "Bluetooth off"
    expect "power off" bluetooth@1 '.enabled == false'
    expect "the item dims" indicator@1 '[.[].items[] | select(.id == "bluetooth")][0] | .icon == "bluetooth_disabled" and .tone == "off"'
    shot off
    ptr_click
    sleep 1.5
    logged power "Bluetooth on"
    expect "power on" bluetooth@1 '.enabled'
    wtype -k Escape
    ptr_away
    sleep 1

    # The graph: both nodes run, nothing absent.
    "$bin" graph >"$out/graph.txt" 2>&1 || bad "spectra graph failed"
    local g
    g=$("$bin" graph --json)
    jq -e '[.nodes[] | select(.name == "bluetooth" or .name == "pairing") | .status] == ["running", "running"]' <<<"$g" >/dev/null ||
        bad "the bluetooth and pairing nodes are not both running"
    jq -e '.absent == []' <<<"$g" >/dev/null || bad "a need is absent"
}
