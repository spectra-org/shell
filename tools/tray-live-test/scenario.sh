# shellcheck shell=bash
# The steps of run.sh; coordinates for 1920x1080, the bar on the left with
# entries = ["tray:chat", "tray", "spacer"]: the chat pill (parley, huddle, in
# the config's order) at y 28 and 60, the rest pill (clipjar, cloudlet,
# tunnel, linkup, lumen, in the tray's order) from y 112, 32 apart, x 24.

popout_up() { hc layers -j | grep -q '"spectra-bar-popout"'; }
# expect <what> <got> <wanted>
expect() {
    if [ "$2" = "$3" ]; then ok "$1: $2"; else bad "$1: got '$2', wanted '$3'"; fi
}
# The fake items' last log line matching $1.
said() { grep "$1" "$rt/tray.log" | tail -1 || true; }
state() {
    timeout 1 "$bin" graph watch tray@1 >"$rt/tray.jsonl" 2>/dev/null || true
    head -1 "$rt/tray.jsonl"
}

scenario() {
    local s
    shot start
    "$bin" graph >"$out/graph.txt" 2>&1 || bad "spectra graph fails"
    grep -q 'tray .*qs .*running' "$out/graph.txt" || bad "the tray node is not running"
    grep -q 'tray@1 .*live' "$out/graph.txt" || bad "tray@1 is not live"
    grep -qi 'absent\|unserved' "$out/graph.txt" && bad "spectra graph: something absent"
    s=$(state)
    expect "items" "$(jq -r '[.state.items[].id] | sort | join(" ")' <<<"$s")" "clipjar cloudlet huddle linkup lumen parley tunnel"
    expect "parley has a menu" "$(jq -r '.state.items[] | select(.id == "parley") | .hasMenu' <<<"$s")" true
    expect "lumen's categories" "$(jq -r '.state.items[] | select(.id == "lumen") | .categories | join(" ")' <<<"$s")" "Settings HardwareSettings"
    grep -q tooltip-sentinel <<<"$s" && bad "a tooltip is published"

    # Click: activate (the chat group's first item is parley).
    ptr_glide 24 28 400
    sleep 1
    ptr_click
    sleep 1
    expect "click activates" "$(said activate)" "tray: activate parley"
    ptr_glide 24 112 300
    sleep 0.5
    ptr_click middle
    sleep 1
    expect "middle click" "$(said secondary)" "tray: secondary clipjar"
    ptr_scroll 1
    sleep 1
    # The app gets the wheel's own delta (a notch down: negative), vertical.
    case $(said scroll) in
    "tray: scroll clipjar -"*" vertical") ok "wheel: $(said scroll)" ;;
    *) bad "wheel: got '$(said scroll)'" ;;
    esac

    # Right click: parley's menu, pinned; its first entry runs and it closes.
    ptr_glide 24 28 400
    sleep 0.5
    ptr_click right
    sleep 2
    popout_up || bad "no popout for the menu"
    shot menu
    ptr_glide "${MENU_X:-120}" "${MENU_Y:-28}" 400
    sleep 0.5
    ptr_click
    sleep 2
    expect "the menu entry reaches the app" "$(said 'menu .* clicked')" "tray: menu 1 clicked"
    popout_up && bad "the menu stays open after an entry"
    shot menu-closed

    # "Move to group": the footer places huddle out of the chat group.
    ptr_glide 960 1070 300
    sleep 1
    ptr_glide 24 60 400
    sleep 0.5
    ptr_click right
    sleep 2
    shot footer
    ptr_glide "${MOVE_X:-120}" "${MOVE_Y:-60}" 400
    sleep 0.5
    ptr_click
    sleep 1
    shot choices
    ptr_glide "${NOGROUP_X:-120}" "${NOGROUP_Y:-120}" 400
    sleep 0.5
    ptr_click
    sleep 2
    expect "huddle placed" "$(jq -c .placed "$XDG_STATE_HOME/spectra/tray-groups.json" 2>/dev/null)" '{"huddle":""}'
    expect "tray@1 has the placement" "$(state | jq -c .state.placed)" '[{"app":"huddle","group":""}]'
    ptr_glide 960 1070 300
    sleep 1
    shot placed

    # The items leave with their process.
    kill "$tray_pid"
    sleep 3
    expect "items gone" "$(state | jq -c '.state.items')" '[]'
    shot gone
}
