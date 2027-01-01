# shellcheck shell=bash
# bluetooth@1 reaches the QML node (the fake BlueZ), pairing@1 the daemon node.

commands_bluetooth() {
    cat <<'J'
{"type":"subscribe","node":"probe","contract":"bluetooth@1"}
{"type":"command","node":"probe","contract":"bluetooth@1","id":12,"name":"discover","args":{"on":true}}
{"type":"command","node":"probe","contract":"bluetooth@1","id":13,"name":"connect","args":{"device":"/org/bluez/hci0/nope"}}
{"type":"command","node":"probe","contract":"pairing@1","id":14,"name":"pair","args":{"device":"/not/bluez"}}
{"type":"command","node":"probe","contract":"pairing@1","id":15,"name":"answer","args":{"accept":true,"pin":""}}
J
}

check_bluetooth() {
    running bluetooth pairing
    live bluetooth@1 pairing@1
    probe '"type":"result","id":12,"ok":true'
    probe '"id":13,"ok":false,"error":"no device /org/bluez/hci0/nope"'
    probe '"id":14,"ok":false,"error":"\\"/not/bluez\\" is not a BlueZ device"'
    probe '"id":15,"ok":false,"error":"no pairing"'
    probe '"id":"bluetooth"'
    probe '"name":"WH-1000 Headphones"'
}
