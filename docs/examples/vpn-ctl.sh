#!/bin/sh
# vpn-ctl: an example command module for Spectra's bar (184): NetworkManager's
# VPN and WireGuard connections, one up at a time.
#   vpn-ctl status [--follow]   one JSON line (stream mode: one per change)
#   vpn-ctl list                the popout's rows, one JSON line each
#   vpn-ctl next | prev         bring up the next / previous connection
#   vpn-ctl up <name> | down    bring one up (the others down) / all down
# In config.toml (a copy of this file on PATH as vpn-ctl):
#   [bar]
#   entries = ["workspaces", "custom:vpn", "spacer", "clock"]
#   [[bar.custom]]
#   name = "vpn"
#   exec = "vpn-ctl status --follow"
#   mode = "stream"
#   on_right_click = "vpn-ctl down"
#   on_scroll_up = "vpn-ctl prev"
#   on_scroll_down = "vpn-ctl next"
#   menu = "vpn-ctl list"
#   private = true
# Needs nmcli. Names with ':' or '\' are not handled (nmcli -t escapes them).
set -eu

self=$0

# Every VPN or WireGuard connection, one name per line, in nmcli's order.
all() {
    nmcli -t -f NAME,TYPE connection show | while IFS=: read -r name type; do
        case $type in vpn | wireguard) printf '%s\n' "$name" ;; esac
    done
}

# The active one as "name:state" (state: activated, activating, …).
active() {
    nmcli -t -f NAME,TYPE,STATE connection show --active | while IFS=: read -r name type state; do
        case $type in vpn | wireguard) printf '%s:%s\n' "$name" "$state" ;; esac
    done | head -n 1
}

json() {
    printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'
}

status() {
    a=$(active)
    name=${a%%:*}
    state=${a#*:}
    if [ -z "$a" ]; then
        printf '{"text":"off","icon":"vpn_key_off","tooltip":"No VPN up","state":"off"}\n'
    elif [ "$state" = activated ]; then
        printf '{"text":"%s","icon":"vpn_lock","tooltip":"Connected · %s","state":"on"}\n' "$(json "$name")" "$(json "$name")"
    else
        printf '{"text":"%s","icon":"vpn_lock","tooltip":"Connecting to %s…","state":"busy"}\n' "$(json "$name")" "$(json "$name")"
    fi
}

list() {
    cur=$(active)
    cur=${cur%%:*}
    all | while read -r name; do
        checked=false
        [ "$name" = "$cur" ] && checked=true
        n=$(json "$name")
        printf '{"label":"%s","checked":%s,"exec":"%s up \\"%s\\""}\n' "$n" "$checked" "$(json "$self")" "$n"
    done
    printf '{"label":"Disconnect","icon":"link_off","exec":"%s down"}\n' "$(json "$self")"
}

down() {
    all | while read -r name; do
        nmcli connection down id "$name" >/dev/null 2>&1 || true
    done
}

up() {
    down
    nmcli connection up id "$1" >/dev/null
}

# The connection `$1` steps (1 next, -1 previous) from the active one.
step() {
    cur=$(active)
    cur=${cur%%:*}
    names=$(all)
    [ -n "$names" ] || exit 0
    count=$(printf '%s\n' "$names" | wc -l)
    at=$(printf '%s\n' "$names" | grep -nxF -- "$cur" | cut -d: -f1 || true)
    [ -n "$at" ] || at=0
    to=$(((at - 1 + $1 + count) % count + 1))
    [ "$at" = 0 ] && [ "$1" -lt 0 ] && to=$count
    up "$(printf '%s\n' "$names" | sed -n "${to}p")"
}

case ${1:-status} in
status)
    status
    if [ "${2:-}" = --follow ]; then
        # One line per NetworkManager change; repeats are fine (the bar
        # draws only changes).
        nmcli monitor | while read -r _; do status; done
    fi
    ;;
list) list ;;
next) step 1 ;;
prev) step -1 ;;
up) up "${2:?vpn-ctl up <name>}" ;;
down) down ;;
*)
    echo "vpn-ctl: status [--follow] | list | next | prev | up <name> | down" >&2
    exit 2
    ;;
esac
