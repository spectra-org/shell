# shellcheck shell=bash
# The steps of run.sh; coordinates for 1920x1080, the bar on the left with
# entries = ["workspaces", "spacer", "clock"] (the filled style: slot n's
# centre at 24,28+32(n-1); with 5 slots and a special workspace open, its
# glyph in the pill below at 24,202).

# workspaces@1 as the daemon has it (the first snapshot of a watch).
ws_state() {
    timeout 1 "$bin" graph watch workspaces@1 2>/dev/null | head -1 | jq -c .state || true
}
# What the state shows: "<active> <open special>" of the first monitor.
shown() { ws_state | jq -r '.monitors[0] | "\(.active) \(.special)"'; }
# The apps on workspace 1, comma-separated.
apps_on_1() { ws_state | jq -r '[.workspaces[] | select(.id == 1) | .windows[].app] | join(",")'; }
hypr_active() { hc activeworkspace -j | jq -r .id; }
hypr_special() { hc monitors -j | jq -r '.[0].specialWorkspace.name'; }
go() { hc dispatch "hl.dsp.focus({ workspace = \"$1\" })" >/dev/null; }
# expect <what> <got> <wanted>
expect() {
    if [ "$2" = "$3" ]; then ok "$1: $2"; else bad "$1: got '$2', wanted '$3'"; fi
}
# wait_for <wanted> <cmd…>: up to 3 s for the command to print it.
wait_for() {
    local want=$1 got=
    shift
    for _ in $(seq 30); do
        got=$("$@")
        [ "$got" = "$want" ] && break
        sleep 0.1
    done
    echo "$got"
}

scenario() {
    shot start
    "$bin" graph >"$out/graph.txt" 2>&1
    local g
    g=$("$bin" graph --json)
    expect "node running" "$(jq -r '.nodes[] | select(.name == "workspaces") | .status' <<<"$g")" running
    expect "contract live" "$(jq -r '.contracts[] | select(.id == "workspaces@1") | .live' <<<"$g")" true
    expect "nothing unserved" "$(jq -c .absent <<<"$g")" "[]"
    expect "state at start" "$(shown)" "1 "
    expect "monitor" "$(ws_state | jq -r '.monitors[0].name')" WAYLAND-1

    # 1. hyprctl switches; the state and the bar follow.
    go 3
    expect "hyprctl to 3" "$(wait_for "3 " shown)" "3 "
    shot on-3

    # 2. The delay the router adds (WSLAT from the probe node), 20 switches.
    for i in $(seq 20); do
        go $((i % 4 + 1))
        sleep 0.3
    done
    local lat
    lat=$(grep -o 'WSLAT [0-9]* [0-9]*' "$rt/shell.log" | awk '{ print $3 }' | sort -n)
    if [ -z "$lat" ]; then
        bad "no WSLAT lines from the probe"
    else
        local n med max
        n=$(wc -l <<<"$lat")
        med=$(sed -n "$(((n + 1) / 2))p" <<<"$lat")
        max=$(tail -1 <<<"$lat")
        echo "ws-live: router delay over $n switches: median ${med} ms, max ${max} ms" | tee "$out/latency.txt"
        [ "$med" -le 16 ] && ok "median delay within a frame" || bad "median delay ${med} ms"
    fi

    # 3. A click on slot 2.
    go 1
    sleep 0.5
    ptr_glide 24 60 300
    sleep 0.5
    ptr_click
    expect "click slot 2" "$(wait_for 2 hypr_active)" 2
    expect "state after the click" "$(wait_for "2 " shown)" "2 "

    # 4. The wheel over the workspaces: down one, up two.
    ptr_scroll 1
    expect "wheel down" "$(wait_for 3 hypr_active)" 3
    ptr_scroll -2
    expect "wheel up" "$(wait_for 1 hypr_active)" 1
    ptr_away

    # 5. A window: its app and glyph reach the state, its title never.
    foot -a wstest -T ws-secret-4711 sleep 600 >/dev/null 2>&1 &
    local addr=
    for _ in $(seq 50); do
        addr=$(hc clients -j | jq -r '.[] | select(.class == "wstest") | .address')
        [ -n "$addr" ] && break
        sleep 0.1
    done
    [ -n "$addr" ] || bad "the foot window did not open"
    expect "window's app" "$(wait_for wstest apps_on_1)" wstest
    if ws_state | grep -q ws-secret-4711 || grep -q ws-secret-4711 "$rt/daemon.log" "$rt/shell.log" 2>/dev/null; then
        bad "the window title reached the daemon"
    else
        ok "the title stays in qs"
    fi
    shot window

    # 6. A special workspace: hyprctl opens it, the bar's glyph closes it.
    hc dispatch "hl.dsp.window.move({ workspace = \"special:magic\", window = \"address:$addr\", follow = false })" >/dev/null
    sleep 0.5
    hc dispatch 'hl.dsp.workspace.toggle_special("magic")' >/dev/null
    expect "special open" "$(wait_for "special:magic" hypr_special)" "special:magic"
    expect "state's special" "$(wait_for "1 magic" shown)" "1 magic"
    expect "special's window" "$(ws_state | jq -r '[.workspaces[] | select(.name == "special:magic") | .windows[].icon] | length')" 1
    sleep 0.5
    shot special
    ptr_glide 24 202 300
    sleep 0.5
    ptr_click
    expect "bar closes the special" "$(wait_for "" hypr_special)" ""
    expect "state's special closed" "$(wait_for "1 " shown)" "1 "
    ptr_away
    sleep 0.5
    shot end
    "$bin" graph >"$out/graph-end.txt" 2>&1

    local log qbad
    log=$(sed 's/\x1b\[[0-9;]*m//g' "$rt/shell.log")
    qbad=$(grep -E '\.(qml|js)(:[0-9]+(:[0-9]+)?:|\[[0-9]+:)|is not a type|is not installed|Type [^ ]+ unavailable|Failed to load|ReferenceError|TypeError|SyntaxError|router: ' <<<"$log" | grep -v 'fonts\|FontLoader' || true)
    if [ -n "$qbad" ]; then bad "QML or router errors: $qbad"; else ok "no QML errors"; fi
}
