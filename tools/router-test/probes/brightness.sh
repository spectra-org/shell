# shellcheck shell=bash
# brightness@1: the keyboard steps through logind, no monitor to control.

commands_brightness() {
    cat <<'J'
{"type":"subscribe","node":"probe","contract":"brightness@1"}
{"type":"command","node":"probe","contract":"brightness@1","id":10,"name":"step_keyboard","args":{"steps":1}}
{"type":"command","node":"probe","contract":"brightness@1","id":11,"name":"key","args":{"focused":null,"steps":1}}
J
}

check_brightness() {
    running brightness
    live brightness@1
    probe '"type":"result","id":10,"ok":true'
    probe '"id":11,"ok":false,"error":"no controllable monitor"'
    grep -q "SetBrightness leds tpacpi::kbd_backlight 2" "$rt/fake.log" || flunk "the keyboard step did not reach logind"
    echo "brightness@1: $(first brightness@1 | jq -c .state || true)"
}
