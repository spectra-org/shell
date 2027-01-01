# shellcheck shell=bash
# The steps of run.sh; coordinates for 1920x1080, the bar on the left with
# entries = ["battery", "status", "spacer"].

# The battery item as the bar gets it (indicator@1's snapshot).
item() {
    contract_state indicator@1 |
        jq -r '[.power.items[] | "\(.icon) \(.tone) \(.charge) \(.label)"] | if . == [] then "none" else join(" ") end'
}
profile() { contract_state power@1 | jq -r .profile; }
# Sets the fake battery: <percent> <state>.
battery() {
    echo "$1 $2" >"$rt/battery"
    sleep 2
}

# The popout's profile segments are in power-profiles-daemon's order; this is the
# first, power saver.
SAVER="100 208"
scenario() {
    "$bin" graph >"$out/graph.txt" 2>&1

    # 1. Low and critical: the item and one notice each. Before any
    # screenshot: grim counts as a screen share, which hides popups.
    battery 14 2
    layer_up spectra-notifications && ok "the low notice shows" || bad "no low notice"
    expect "item low" "$(item)" "battery_0_bar warn low 14%"
    battery 4 2
    expect "item critical" "$(item)" "battery_alert urgent critical 4%"
    layer_up spectra-notifications && ok "the critical notice shows" || bad "no critical notice"
    shot critical
    "$bin" history >"$out/history.txt" 2>&1 || true
    expect "notices" "$(grep -c 'Battery \(low\|critical\)' "$out/history.txt" || true)" 2
    battery 64 2

    # 2. The item, published by the power node.
    expect "item at start" "$(item)" "battery_4_bar normal none 64%"
    shot discharging

    battery 41 1
    expect "item charging" "$(item)" "battery_charging_30 active charging 41%"
    shot charging
    battery 64 2

    # 3. The popout on hover, then pinned by a click.
    ptr_glide 24 25 300
    sleep 2
    popout_up && ok "hover: the popout opens" || bad "hover: no popout"
    shot popout-hover
    ptr_click
    sleep 1
    ptr_away
    sleep 1.5
    popout_up && ok "a click pins the popout" || bad "pinned: the popout closed"
    # The first profile segment, power saver.
    expect "profile at start" "$(profile)" balanced
    ptr_glide $SAVER 300
    sleep 0.3
    ptr_click
    # The switch goes node → D-Bus → the fake → back as state: slower under
    # load than a fixed wait.
    v=
    for _ in $(seq 20); do
        v=$(profile)
        [ "$v" = power-saver ] && break
        sleep 0.25
    done
    expect "popout: power saver" "$v" power-saver
    grep -q "fake-power: profile power-saver" "$rt/power.log" && ok "power-profiles-daemon got it" || bad "the profile did not reach the fake daemon"
    popout_up || bad "pinned: the popout closed on the switch"
    shot popout-saver
    wtype -k Escape
    ptr_away
    sleep 1.5
    popout_up && bad "Esc did not close the popout"

    # 4. The lock's battery card (no PAM, the nested Hyprland only).
    "$bin" lock >"$rt/lock.log" 2>&1 || true
    sleep 3
    shot lock

    # 5. The graph.
    expect_graph power indicator@1 power@1
}
