# shellcheck shell=bash
# tray@1 reaches the QML node; a placement lands in the (temp) state dir.

commands_tray() {
    cat <<'J'
{"type":"subscribe","node":"probe","contract":"tray@1"}
sleep 1
{"type":"command","node":"probe","contract":"tray@1","id":19,"name":"activate","args":{"item":"nope"}}
{"type":"command","node":"probe","contract":"tray@1","id":20,"name":"place","args":{"id":"Signal_status_icon_1","group":"chat"}}
J
}

check_tray() {
    running tray
    live tray@1
    probe '"id":19,"ok":false,"error":"no tray item nope"'
    probe '"id":20,"ok":true'
    probe '"placed":\[{"app":"signal","group":"chat"}\]'
}
