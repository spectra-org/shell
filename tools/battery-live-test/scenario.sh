# shellcheck shell=bash
# The steps of run.sh; coordinates for 1920x1080, the bar on the left with
# entries = ["battery", "status", "spacer"].

layer_up() { hc layers -j | grep -q "\"$1\""; }
popout_up() { layer_up spectra-bar-popout; }
# The battery item as the bar gets it (indicator@1's snapshot).
item() {
    timeout 1 "$bin" graph watch indicator@1 >"$rt/indicator.jsonl" 2>/dev/null || true
    head -1 "$rt/indicator.jsonl" | python3 -c '
import json, sys
items = json.loads(sys.stdin.readline())["state"]["power"]["items"]
print(*[" ".join((i["icon"], i["tone"], i["charge"], i["label"])) for i in items] or ["none"])
'
}
profile() {
    timeout 1 "$bin" graph watch power@1 >"$rt/power.jsonl" 2>/dev/null || true
    head -1 "$rt/power.jsonl" | python3 -c 'import json, sys; print(json.loads(sys.stdin.readline())["state"]["profile"])'
}
# expect <what> <got> <wanted>
expect() {
    if [ "$2" = "$3" ]; then ok "$1: $2"; else bad "$1: got '$2', wanted '$3'"; fi
}
# Sets the fake battery: <percent> <state>.
battery() {
    echo "$1 $2" >"$rt/battery"
    sleep 2
}

# The popout's profile segments are in power-profiles-daemon's order; this is the
# first, power saver.
SAVER="100 208"
scenario() {
    local v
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
    "$bin" graph >"$out/graph-end.txt" 2>&1
    v=$(awk '$2 ~ /^(qs|daemon)$/ { print $1 "=" $3 }' "$out/graph-end.txt" | sort | tr '\n' ' ')
    expect "graph nodes" "$v" "audio=running bluetooth=running brightness=running modes=running network=running pairing=running power=running privacy=running radios=running shell=running tray=running weather=running workspaces=running "
    if grep -qi 'absent\|unserved\|nobody' "$out/graph-end.txt"; then
        bad "graph: $(grep -i 'absent\|unserved\|nobody' "$out/graph-end.txt" | head -3)"
    else
        ok "graph: every contract live, no need unserved"
    fi
    grep -E '^  (indicator|power)@1' "$out/graph-end.txt" || true
}
