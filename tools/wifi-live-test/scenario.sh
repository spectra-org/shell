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
