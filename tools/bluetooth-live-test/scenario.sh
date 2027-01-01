# shellcheck shell=bash
# The steps of run.sh; coordinates for 1920x1080, the bar on the left with
# entries = ["bluetooth", "spacer"] (the glyph at 24,25). The popout's rows:
# the switch at 332,28, the first paired device's button at 332,78, a new
# device's Pair at 322,142 below one paired device, 36 px per row (pair_y), the code card's
# Pair 100 px below its row's.

logged() { grep -q "$2" "$rt/fake.log" || bad "$1: the fake BlueZ logged no \"$2\""; }
device() { echo "(.paired + .found)[] | select(.name == \"$1\")"; }
# The y of a new device's Pair button: rows are 36 px, paired ones first.
pair_y() {
    local s i
    s=$(contract_state bluetooth@1 3)
    i=$(jq --arg n "$1" '(.paired | length) - 1 + ([.found[].name] | index($n))' <<<"$s")
    echo $((142 + 36 * i))
}

scenario() {
    expect_state "the bar item" indicator@1 '[.[].items[] | select(.id == "bluetooth")][0].icon == "bluetooth_connected"' 3

    # Opened by hover: the device list, discovery on.
    ptr_glide 24 25 300
    sleep 2
    popout_up || bad "hover: the popout did not open"
    shot hover
    expect_state "the device list" bluetooth@1 '.enabled and .discovering and ([.paired[].name] == ["WH-1000 Headphones"]) and ([.found[].name] | sort == ["Car Kit", "K380 Keyboard"])' 3
    logged hover "discovery on"

    # Disconnect, then connect the headphones.
    ptr_glide 120 30 300
    ptr_glide 332 78 300
    sleep 0.5
    ptr_click
    sleep 1
    logged disconnect "disconnect WH-1000 Headphones"
    expect_state disconnect bluetooth@1 "$(device "WH-1000 Headphones").connected == false" 3
    ptr_click
    sleep 1
    logged connect "connect WH-1000 Headphones"
    expect_state connect bluetooth@1 "$(device "WH-1000 Headphones").connected" 3

    # Pair the keyboard: the code to confirm, then Pair.
    local y
    y=$(pair_y "K380 Keyboard")
    ptr_glide 322 "$y" 300
    sleep 0.5
    ptr_click
    sleep 1.5
    expect_state "the code to confirm" pairing@1 '.pairing.step == "confirm" and .pairing.passkey == 482915' 3
    shot code
    popout_up || bad "pair: the popout closed"
    ptr_glide 318 $((y + 100)) 300
    sleep 0.5
    ptr_click
    sleep 2
    logged confirm "paired K380 Keyboard"
    expect_state "the keyboard paired" bluetooth@1 "$(device "K380 Keyboard") | .paired == null and .connected" 3
    expect_state "the pairing ended" pairing@1 '.pairing == null' 3

    # Pair the car kit: a PIN typed into the field, which has the keyboard
    # without a click (the popout pinned itself) and keeps its text while the
    # device list changes (a speaker comes in reach mid-PIN).
    y=$(pair_y "Car Kit")
    ptr_glide 322 "$y" 300
    sleep 0.5
    ptr_click
    sleep 1.5
    expect_state "the PIN asked" pairing@1 '.pairing.step == "pin"' 3
    ptr_away
    sleep 1
    popout_up || bad "pin: the popout closed when the pointer left"
    wtype -d 40 00
    sleep 2.5
    logged pin "a speaker came in reach"
    expect_state "a device mid-PIN" bluetooth@1 '[.found[].name] | index("Flip Speaker") != null' 3
    wtype -d 40 00
    sleep 0.5
    shot pin-typed
    wtype -k Return
    sleep 2
    logged pin "PIN for Car Kit right"
    logged pin "paired Car Kit"
    expect_state "the car kit paired" bluetooth@1 '[.paired[].name] | index("Car Kit") != null' 3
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
    expect_state "power off" bluetooth@1 '.enabled == false' 3
    expect_state "the item dims" indicator@1 '[.[].items[] | select(.id == "bluetooth")][0] | .icon == "bluetooth_disabled" and .tone == "off"' 3
    shot off
    ptr_click
    sleep 1.5
    logged power "Bluetooth on"
    expect_state "power on" bluetooth@1 '.enabled' 3
    wtype -k Escape
    ptr_away
    sleep 1

    expect_graph bluetooth pairing
}
