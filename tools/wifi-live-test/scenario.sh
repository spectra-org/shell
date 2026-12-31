# shellcheck shell=bash
# The steps of run.sh; coordinates for 1920x1080, the bar on the left with
# entries = ["status", "spacer"] (Wi-Fi glyph at 24,25; the popout's
# Neighbour-5G row at 146,146).

popout_up() { hc layers -j | grep -q '"spectra-bar-popout"'; }
matches() { grep -c 'a secret was given, it matches' "$rt/fake.log" || true; }

# Picks Neighbour-5G in the open popout, types the password (no click in the
# field: it must have the keyboard already) and sends it.
#   pick_and_type <name of the run>
pick_and_type() {
    local before
    before=$(matches)
    ptr_glide 120 30 300
    ptr_glide 146 146 400
    sleep 1
    ptr_click
    sleep 1.5
    popout_up || bad "$1: the popout closed when the row was picked"
    wtype -d 40 "$psk"
    sleep 1
    shot "$1-typed"
    popout_up || bad "$1: the popout closed while typing"
    wtype -k Return
    sleep 2
    [ "$(matches)" -gt "$before" ] || bad "$1: NetworkManager did not get the typed password"
    wtype -k Escape
    ptr_away
    sleep 1.5
    popout_up && bad "$1: Esc did not close the popout"
    true
}

scenario() {
    # Opened by hover.
    ptr_glide 24 25 300
    sleep 2
    popout_up || bad "hover: the popout did not open"
    pick_and_type hover

    # Opened by a click (pinned at once).
    ptr_glide 24 25 300
    sleep 1
    ptr_click
    sleep 1.5
    popout_up || bad "click: the popout did not open"
    pick_and_type click

    # Settings › Wi-Fi.
    "$bin" settings wifi
    settings_wifi
}

# Settings › Wi-Fi: the Neighbour-5G row sits at +363,+235 of the window.
settings_wifi() {
    local at wx wy before
    for _ in $(seq 100); do
        at=$(hc clients -j | python3 -c '
import json, sys
for c in json.load(sys.stdin):
    if c["title"] == "Spectra Settings":
        print(*c["at"])
')
        [ -n "$at" ] && break
        sleep 0.2
    done
    [ -n "$at" ] || {
        bad "settings: no settings window"
        return
    }
    read -r wx wy <<<"$at"
    before=$(matches)
    ptr_glide $((wx + 363)) $((wy + 235)) 500
    sleep 1
    ptr_click
    sleep 1.5
    wtype -d 40 "$psk"
    sleep 1
    shot settings-typed
    wtype -k Return
    sleep 2
    [ "$(matches)" -gt "$before" ] || bad "settings: NetworkManager did not get the typed password"
}

# The row pick again and again (WIFI_STRESS=<rounds>), with the timings that
# raced the focus grab: picked soon after a hover open, quickly, on a pinned
# popout, by a double click, with the compositor stalled. Each round must
# keep the popout open with the keyboard; then Esc (even rounds) or a click
# outside (odd ones) closes it. First: a hover-opened one closes on leaving.
#   stress <rounds>
stress() {
    local i v lost=0
    # Hover alone: leaving closes it.
    ptr_glide 24 25 200
    sleep 1
    popout_up || bad "stress: the popout did not open on hover"
    ptr_away
    sleep 1.2
    popout_up && bad "stress: the hover-opened popout stayed after the pointer left"
    for i in $(seq "$1"); do
        v=$((i % 6))
        case $v in
        0) # hover, unhurried
            ptr_glide 24 25 300
            sleep 1.3
            ptr_glide 146 146 300
            sleep 0.5
            ptr_click
            ;;
        1) # hover, quick
            ptr_glide 24 25 150
            sleep 0.5
            ptr_glide 146 146 120
            ptr_click
            ;;
        2) # pinned by a click on the entry
            ptr_glide 24 25 200
            sleep 0.4
            ptr_click
            sleep 0.6
            ptr_glide 146 146 200
            ptr_click
            ;;
        3) # hover, double click
            ptr_glide 24 25 200
            sleep 0.8
            ptr_glide 146 146 200
            ptr_dblclick
            ;;
        4) # hover, picked during the grow
            ptr_glide 24 25 120
            sleep 0.3
            ptr_glide 146 146 80
            ptr_click
            ;;
        5) # hover; the host compositor stalls the nested one's frames for
            # 300 ms right after the click (a busy compositor): the
            # popout's commit with its new keyboard mode comes late.
            ptr_glide 24 25 200
            sleep 1
            ptr_glide 146 146 200
            sleep 0.4
            ptr_click
            sleep 0.03
            kill -STOP "$HOST_PID"
            sleep 0.3
            kill -CONT "$HOST_PID"
            ;;
        esac
        sleep 1.2
        if ! popout_up; then
            bad "stress $i (variant $v): the popout closed when the row was picked"
            lost=$((lost + 1))
            shot "stress-$i-closed"
        elif [ $((i % 2)) = 0 ]; then
            wtype -k Escape
            sleep 0.6
            popout_up && bad "stress $i (variant $v): Esc did not close the popout (no keyboard)"
        else
            ptr_glide 960 600 200
            sleep 0.3
            ptr_click
            sleep 0.6
            popout_up && bad "stress $i (variant $v): a click outside did not close the popout"
        fi
        ptr_away
        sleep 1
        popout_up && {
            ptr_click
            sleep 0.5
        }
    done
    echo "wifi-live: stress: $lost of $1 rounds lost the popout"
}
