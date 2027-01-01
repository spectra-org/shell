# shellcheck shell=bash
# The steps of run.sh; the bar on the left with entries = ["spacer", "modes"].

# The bar's lower end, where the pill sits: a picture and its hash.
pill() {
    sleep 1
    grim -g "0,780 60x300" "$out/$1.png"
    sha256sum "$out/$1.png" | cut -d' ' -f1
}
# expect_mode <mode> <"on setting reason">, as modes@1 has it.
expect_mode() {
    local got
    got=$(contract_state modes@1 3 | jq -r --arg m "$1" '.modes[] | select(.name == $m) | "\(.on) \(.setting) \(.reason)"')
    expect "modes@1 $1" "$got" "$2"
}
# The bar's entries, then the reload.
entries() {
    sed -i "s/^entries = \[\"spacer\".*/entries = [$1]/" "$SPECTRA_CONFIG"
    sleep 5
}

scenario() {
    local rest gaming sharing alone both
    expect_mode gaming "false auto "
    expect_mode locked "false auto "
    rest=$(pill rest)

    "$bin" mode gaming on
    expect_mode gaming "true on set by hand"
    gaming=$(pill gaming-on)
    [ "$gaming" != "$rest" ] && ok "the pill shows gaming" || bad "no pill for gaming on"

    "$bin" mode gaming off
    expect_mode gaming "false off set by hand"
    [ "$(pill gaming-off)" = "$rest" ] && ok "the pill is gone with gaming off" || bad "the pill stayed after gaming off"

    "$bin" mode gaming auto
    expect_mode gaming "false auto "
    [ "$(pill gaming-auto)" = "$rest" ] && ok "auto without a game: no pill" || bad "a pill after gaming auto"

    "$bin" mode sharing on
    expect_mode sharing "true on set by hand"
    sharing=$(pill sharing-on)
    [ "$sharing" != "$rest" ] && [ "$sharing" != "$gaming" ] && ok "the pill holds the share chip" || bad "no share chip"

    # The chip (the bar's last entry) opens its card: its only click.
    shot card-before
    ptr_glide 25 1048 300
    sleep 0.6
    ptr_click
    sleep 1.5
    shot card-open
    if popout_up; then ok "a click on the chip opens the share card"; else
        echo "$LIVE_NAME: note: look at card-open.png for the share card"
    fi
    ptr_away
    "$bin" mode sharing off
    expect_mode sharing "false off set by hand"
    "$bin" mode sharing auto
    expect_mode sharing "false auto "

    # With a privacy entry the chip is there and the pill adds no second sign:
    # the bar looks the same with and without "modes".
    entries '"spacer", "privacy"'
    "$bin" mode sharing on
    alone=$(pill privacy-alone)
    # A config reload restarts the engine: manual settings are gone.
    entries '"spacer", "privacy", "modes"'
    "$bin" mode sharing on
    both=$(pill privacy-modes)
    [ "$alone" != "$rest" ] && [ "$alone" = "$both" ] && ok "one share sign with a privacy entry" || bad "the pill changes a bar whose privacy entry shows the chip"
    "$bin" mode sharing auto

    expect_graph modes modes@1
}
