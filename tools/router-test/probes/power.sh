# shellcheck shell=bash
# power@1 (the daemon node): the profile and a power action reach the fakes.

commands_power() {
    cat <<'J'
{"type":"subscribe","node":"probe","contract":"power@1"}
sleep 1
{"type":"command","node":"probe","contract":"power@1","id":7,"name":"set_profile","args":{"profile":"power-saver"}}
{"type":"command","node":"probe","contract":"power@1","id":8,"name":"set_profile","args":{"profile":"turbo"}}
{"type":"command","node":"probe","contract":"power@1","id":9,"name":"act","args":{"action":"suspend"}}
J
}

check_power() {
    running power
    live power@1
    probe '"percent":64'
    probe '"id":7,"ok":true'
    probe '"id":8,"ok":false,"error":"no profile \\"turbo\\""'
    probe '"id":9,"ok":true'
    probe '"icon":"battery_4_bar"'
    grep -q "fake-power: profile power-saver" "$rt/power.log" || flunk "the profile did not reach power-profiles-daemon"
    grep -q "fake-radios: logind Suspend" "$rt/fake.log" || flunk "suspend did not reach the (fake) logind"
    echo "power@1: $(first power@1 | jq -c '.state | {percent, profile, batteries: [.batteries[].device]}' || true)"
}
