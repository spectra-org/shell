#!/bin/sh
# vpn-plugin: an example process plugin for Spectra (184, tier 3): the VPN
# entry of vpn-ctl.sh as one long-running program. It follows NetworkManager
# with `nmcli monitor`, so it starts no command per click; a left click or the
# wheel steps through the connections, a right click takes them down, the
# popout lists them. Needs nmcli, and vpn-ctl.sh and spectra-plugin.sh beside
# it (or VPN_CTL). In config.toml:
#   [bar]
#   entries = ["workspaces", "plugin:vpn", "spacer", "clock"]
#   [plugins.vpn]
#   exec = "/path/to/vpn-plugin.sh"
#   on_demand = true
set -u
here=$(dirname "$(readlink -f "$0")")
. "$here/spectra-plugin.sh"
ctl=${VPN_CTL:-$here/vpn-ctl.sh}

show() {
    sp_line "$("$ctl" status | sed 's/^{/{"private":true,/')"
    # vpn-ctl's rows carry a command; here the label is the row's id.
    sp_menu "$("$ctl" list | sed 's/,"exec":.*}$/}/; s/^{"label":"\([^"]*\)"/{"id":"\1","label":"\1"/' | paste -sd, -)"
}

act() {
    "$ctl" "$@" 2>&1 | while IFS= read -r l; do sp_log "$l"; done
}

sp_hello vpn 0.1.0
show
nmcli monitor | while read -r _; do show; done &
watcher=$!
trap 'kill $watcher 2>/dev/null' EXIT

while IFS= read -r msg; do
    case $(sp_type "$msg") in
    click)
        case $(sp_field "$msg" button) in
        right) act down ;;
        *) act next ;;
        esac
        ;;
    scroll)
        case $(sp_field "$msg" direction) in
        up) act prev ;;
        *) act next ;;
        esac
        ;;
    open) show ;;
    pick)
        id=$(sp_field "$msg" id)
        if [ "$id" = Disconnect ]; then act down; else act up "$id"; fi
        ;;
    stop) break ;;
    esac
done
