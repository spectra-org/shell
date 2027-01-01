# shellcheck shell=bash
# The steps of run.sh; the bar on the left with entries = ["spacer", "home",
# "nextcloud", "connect"]: each entry's centre counts from the screen's bottom.

closed() {
    ptr_away
    sleep 1.5
    popout_up || return 0
    # A pinned one closes on a click outside.
    ptr_glide 960 500 300
    sleep 0.5
    ptr_click
    sleep 1.5
    ! popout_up
}
check() { # name, y
    ptr_glide 25 "$2" 300
    sleep 1.5
    shot "$1-hover"
    if popout_up; then ok "$1 opens its popout on hover"; else bad "$1: no popout on hover"; fi
    # Esc with the pointer still on the entry, as right after a click.
    ptr_click
    sleep 0.8
    wtype -k Escape
    sleep 1.5
    if popout_up; then bad "$1: Esc does not close the pinned popout"; else ok "$1: Esc closes the pinned popout"; fi
    ptr_click
    sleep 0.5
    ptr_away
    sleep 1.5
    shot "$1-pinned"
    if popout_up; then ok "$1 stays after a click"; else bad "$1: not pinned"; fi
    closed || bad "$1: the popout does not close"
}

scenario() {
    shot bar
    check home "${HOME_Y:-950}"
    check nextcloud "${NEXTCLOUD_Y:-1008}"
    check connect "${CONNECT_Y:-1050}"

    "$(command -v qs)" ipc -p "$shell_dir" call probe devices >>"$rt/ipc.log" 2>&1 || bad "the probe's ipc call failed"
    sleep 1.5
    shot devices
    if popout_up; then ok "the launcher's device row opens the connect menu"; else bad "no connect menu from the device row"; fi
    closed || bad "the connect menu does not close"

    expect_graph
    local g n
    g=$("$bin" graph --json)
    # Views only: in the graph, with no process to run.
    for n in home connect nextcloud; do
        if jq -e --arg n "$n" 'any(.nodes[]; .name == $n)' >/dev/null <<<"$g"; then ok "graph: the $n node"; else bad "no $n node"; fi
    done
}
