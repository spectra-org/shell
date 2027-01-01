# shellcheck shell=bash
# modes@1 (the modes node, daemon): a set reaches the engine.

commands_modes() {
    cat <<'J'
{"type":"subscribe","node":"probe","contract":"modes@1"}
{"type":"command","node":"probe","contract":"modes@1","id":21,"name":"set","args":{"mode":"locked","setting":"on"}}
{"type":"command","node":"probe","contract":"modes@1","id":22,"name":"set","args":{"mode":"gaming","setting":"on"}}
J
}

check_modes() {
    local md
    running modes
    live modes@1
    probe '"id":21,"ok":false,"error":"mode locked cannot be switched"'
    probe '"type":"result","id":22,"ok":true'
    md=$(first modes@1 || true)
    echo "modes@1: $(jq -c '[.state.modes[] | select(.on)]' <<<"$md" 2>&1 || echo "$md")"
    jq -e '.state.modes[] | select(.name == "gaming") | .on and .setting == "on"' >/dev/null <<<"$md" ||
        flunk "modes@1's set did not reach the engine"
}
