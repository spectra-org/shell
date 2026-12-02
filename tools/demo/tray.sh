# shellcheck shell=bash
# The demo's tray and notification history, sourced by tools/demo/record:
# fake tray items (tray.py), grouping switched on live (the daemon reloads its
# config file when it changes), hovers and clicks with the demo's pointer
# (pointer.sh), notifications from invented senders and the history panel.

# Flat at first: no groups (tray_group_on adds them).
tray_config() {
    printf '%s\n' '' '[bar.tray]' 'look = "pills"' >>"$1"
}

# The items need the shell's StatusNotifierWatcher: started after qs.
#   tray_windows <runtime dir>
tray_windows() {
    local rt=$1 _
    python3 "$DEMO_HERE_TRAY/tray.py" 2>"$rt/tray.log" &
    for _ in $(seq 100); do
        grep -q registered "$rt/tray.log" && break
        sleep 0.1
    done
}
DEMO_HERE_TRAY=$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")

# Groups on, live: chat apps first, a collapsed group of background helpers,
# the rest (Lumen, Linkup) last. A new file over the config, so the daemon's
# watcher sees one complete change.
tray_group_on() {
    local c=$SPECTRA_CONFIG
    cp "$c" "$c.new"
    printf '%s\n' '' '[[bar.tray.groups]]' 'items = ["parley", "huddle"]' \
        '' '[[bar.tray.groups]]' 'items = ["cloudlet", "tunnel", "clipjar"]' 'collapsed = true' >>"$c.new"
    mv "$c.new" "$c"
}

# Where the grouped tray sits at 1920x1080 (above the clock and the audio entry):
# Parley first in the chat pill, the collapsed group's chevron below it.
tray_hover_menu() { ptr_glide 24 802 900; }
tray_open_group() {
    ptr_glide 24 878 500
    sleep 0.7
    ptr_click
}

# Notifications from invented senders, a second of air between them.
notif_burst() {
    local pics=$DEMO_REPO/tools/gallery/icons/pictures
    notify Vesktop vesktop "Mira" "Are we still on for the climbing gym tonight?" "$pics/avatar-M.png"
    sleep 0.8
    notify Thunderbird thunderbird "Northwind Tickets" "Your order #88213 is confirmed: 2 seats, row F"
    sleep 0.8
    notify Steam steam "Lantern Drift" "The update is installed and ready to play"
    sleep 0.8
    notify Vesktop vesktop "Mira" "I'll bring the chalk. 7:30 at the entrance?" "$pics/avatar-M.png"
    sleep 0.8
    notify Obsidian obsidian "Daily note" "Friday, 4 December: 3 tasks carried over"
}

history() { hypr dispatch 'hl.dsp.global("spectra:history")'; }
# The history panel at 1920x1080 (the stacks look): the pointer runs down the
# cards, then clicks "Clear all" in its header.
history_browse() {
    ptr_glide 1380 300 900
    sleep 0.3
    ptr_glide 1380 560 1100
}
history_clear_all() {
    ptr_glide 1482 31 800
    sleep 1.2
    ptr_click
}

# DEMO_SCENARIO=tray: the part alone, frames for each moment.
scenario_tray() {
    at 2.0 "tray flat"
    frame tray-flat
    at 3.0 "groups on"
    tray_group_on
    at 6.0
    frame tray-grouped
    at 6.5 "a menu"
    tray_hover_menu
    at 9.0
    frame tray-menu
    at 9.5 "a group opens"
    tray_open_group
    at 12.0
    frame tray-group-open
    at 12.5 "notifications"
    ptr_away
    notif_burst
    at 19.0
    frame notif-popups
    at 22.0 "history"
    history
    history_browse
    at 24.0
    frame history-open
    at 24.5 "clear all"
    history_clear_all
    at 27.0
    frame history-cleared
    ptr_away
    history
    at 29.0
    frame history-closed
    at 30.0
}
