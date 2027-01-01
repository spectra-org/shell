# shellcheck shell=bash
# What a scenario checks with.

bad() {
    echo "$LIVE_NAME: FAIL $*" >&2
    fail=1
}
ok() { echo "$LIVE_NAME: ok $*"; }
logs() {
    cp "$rt"/*.log "$out/" 2>/dev/null || true
    cp "$rt"/hypr/*/hyprland.log "$out/" 2>/dev/null || true
}
shot() { grim "$out/$1.png"; }

#   expect <what> <got> <wanted>
expect() {
    if [ "$2" = "$3" ]; then ok "$1: $2"; else bad "$1: got '$2', wanted '$3'"; fi
}
#   expect_in <what> <got> <wanted part>
expect_in() {
    case $2 in *"$3"*) ok "$1: $2" ;; *) bad "$1: got '$2', wanted '$3' in it" ;; esac
}

layer_up() { hc layers -j | grep -q "\"$1\""; }
popout_up() { layer_up spectra-bar-popout; }

# The first message of a watch: the contract as the daemon has it now.
#   snapshot <contract> [seconds to wait, default 1]
snapshot() { timeout "${2:-1}" "$bin" graph watch "$1" 2>/dev/null | head -1 || true; }
# Its state, as one line of JSON ({}'s when nothing came).
#   contract_state <contract> [seconds]
contract_state() {
    local l
    l=$(snapshot "$@")
    [ -n "$l" ] || l='{"state":{}}'
    jq -c .state <<<"$l" 2>/dev/null || true
}
# Waits up to 5 reads for a jq filter to hold on a contract's state.
#   expect_state <what> <contract> <filter> [seconds per read]
expect_state() {
    local s
    for _ in 1 2 3 4 5; do
        s=$(contract_state "$2" "${4:-1}")
        jq -e "$3" <<<"$s" >/dev/null && return 0
        sleep 0.5
    done
    bad "$1 ($2: $s)"
}

# `spectra graph`: each named node running, each named contract live, and no
# need absent or unserved. Name only what the test is about.
#   expect_graph <node | contract@n>...
expect_graph() {
    local g text n
    text=$("$bin" graph 2>&1) || bad "spectra graph fails"
    printf '%s\n' "$text" >"$out/graph-end.txt"
    g=$("$bin" graph --json) || g='{}'
    for n in "$@"; do
        case $n in
        *@*)
            if jq -e --arg n "$n" 'any(.contracts[]; .id == $n and .live)' <<<"$g" >/dev/null; then
                ok "graph: $n live"
            else
                bad "graph: $n is not live"
            fi
            ;;
        *) expect "graph: $n node" "$(jq -r --arg n "$n" '.nodes[] | select(.name == $n) | .status' <<<"$g")" running ;;
        esac
    done
    if jq -e '.absent == []' <<<"$g" >/dev/null && ! grep -qiE 'absent|unserved|nobody' <<<"$text"; then
        ok "graph: no need absent or unserved"
    else
        bad "graph: a need is absent or unserved: $(grep -iE 'absent|unserved|nobody' <<<"$text" | head -3)"
    fi
}

# The shell's log has no QML or router error.
#   expect_no_qml_errors [more lines to ignore, a grep pattern]
expect_no_qml_errors() {
    local errors
    errors=$(sed 's/\x1b\[[0-9;]*m//g' "$rt/shell.log" |
        grep -E '\.(qml|js)(:[0-9]+(:[0-9]+)?:|\[[0-9]+:)|is not a type|is not installed|Type [^ ]+ unavailable|Failed to load|ReferenceError|TypeError|SyntaxError|router: ' |
        grep -v "fonts\|FontLoader${1:+\\|$1}" || true)
    if [ -z "$errors" ]; then ok "no QML errors"; else bad "QML or router errors: $(head -5 <<<"$errors")"; fi
}
