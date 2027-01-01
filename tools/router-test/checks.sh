# shellcheck shell=bash
# What a probe group checks with: g (spectra graph --json) and the probe's
# replies.

flunk() {
    echo "router-load: FAIL $*" >&2
    fail=1
}
check() { # <jq filter on the graph> <message>
    jq -e "$1" <<<"$g" >/dev/null || flunk "$2"
}
running() { # node...
    local n
    for n in "$@"; do
        check ".nodes[] | select(.name == \"$n\") | .status == \"running\"" "the $n node is not running"
    done
}
live() { # contract...
    local c
    for c in "$@"; do
        check ".contracts[] | select(.id == \"$c\") | .live" "$c is not live"
    done
}
probe() { # a pattern in what the probe got
    grep -q "$1" "$rt/probe.out" || flunk "probe: no $1"
}
first() { # a contract's state now, as `spectra graph watch` has it
    timeout 2 "$bin" graph watch "$1" | head -1
}
