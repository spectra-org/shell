# shellcheck shell=bash
# audio@1 and indicator@1 reach the audio node (no PipeWire here: no output).

commands_audio() {
    cat <<'J'
{"type":"subscribe","node":"probe","contract":"indicator@1"}
{"type":"command","node":"probe","contract":"audio@1","id":4,"name":"set_volume","args":{"input":false,"volume":0.5}}
{"type":"command","node":"probe","contract":"indicator@1","id":5,"to":"audio","name":"act","args":{"id":"audio","action":"bogus","dir":0,"choice":""}}
{"type":"command","node":"probe","contract":"indicator@1","id":6,"to":"audio","name":"act","args":{"id":"audio","action":"mute","dir":0,"choice":""}}
J
}

check_audio() {
    running audio
    live audio@1 indicator@1
    probe '"id":4,"ok":false,"error":"no output"'
    probe '"id":5,"ok":false,"error":"no action bogus"'
    probe '"type":"result","id":6,"ok":true'
    probe '"icon":"no_sound"'
    echo "indicator@1: $(first indicator@1 | jq -c '[.state[].items[] | {id, icon, tone}]' || true)"
}
