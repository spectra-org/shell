# shellcheck shell=bash
# network@1 and radios@1: commands to the QML node and back.

commands_network() {
    cat <<'J'
{"type":"subscribe","node":"probe","contract":"network@1"}
{"type":"command","node":"probe","contract":"network@1","id":1,"name":"scan","args":{"on":true}}
{"type":"command","node":"probe","contract":"network@1","id":2,"name":"forget","args":{"name":"nope"}}
{"type":"command","node":"probe","contract":"radios@1","id":3,"name":"block","args":{"radio":"wifi","blocked":true}}
J
}

check_network() {
    running network
    live network@1 radios@1
    echo "network@1: $(first network@1 | jq -c '.state | {present, enabled, scanning, current: .current.name, networks: [.networks[].name]}' || true)"
    probe '"type":"result","id":1,"ok":true'
    probe '"id":2,"ok":false,"error":"no network nope"'
    probe '"id":3,"ok":false,"error":"radios@1 is not in probe'"'"'s needs"'
    probe '"scanning":true'
    probe '"id":"wifi"'
}
