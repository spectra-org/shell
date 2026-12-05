# shellcheck shell=bash
# shellcheck disable=SC2154 # here, repo, fake: set by tools/demo/record
# The demo's passwords part, sourced by tools/demo/record: a throwaway
# Vaultwarden on 127.0.0.1 with an invented account and logins (vw_register,
# the vault's test-only example), the vault service signed in and unlocked,
# a private accessibility bus for autofill, the Passwords window on workspace
# 4 and a sign-in page (login_form.py) on 5. Never the user's Bitwarden.
# Needs vaultwarden, curl, wtype, vw_register (DEMO_VW_REGISTER, else on
# PATH), at-spi2-core (DEMO_ATSPI, else found on GI_TYPELIB_PATH), python3
# with pygobject and GTK 3.

vault_port=18231
vault_email=mira@larkspur.example
vault_master="lantern-harbour-orbit"

# The invented logins: two for the sign-in page (app://northwind, its window
# class) and a few sites, one with a TOTP.
vault_items() {
    cat <<'EOF'
[
  {"name": "Larkspur", "user": "mira@larkspur.example", "pass": "tide-pool-paper-73", "uris": ["https://larkspur.example"]},
  {"name": "Northwind Mail", "user": "mira.calder", "pass": "Qx7!rain-gutter", "uris": ["https://mail.northwind.example", "app://northwind"], "totp": "JBSWY3DPEHPK3PXP"},
  {"name": "Northwind Mail (studio)", "user": "studio@larkspur.example", "pass": "harbour-lights-55", "uris": ["https://mail.northwind.example", "app://northwind"]},
  {"name": "Harbour Bank", "user": "4471 0091", "pass": "copper-kettle-19", "uris": ["https://harbour-bank.example"]},
  {"name": "Paper Satellites forum", "user": "mira", "pass": "orbit&lantern42", "uris": ["https://forum.papersatellites.example"]},
  {"name": "Glass Harbour Records", "user": "mira@larkspur.example", "pass": "lowtide-choir-8", "uris": ["https://shop.glassharbour.example"]},
  {"name": "Quarry Git", "user": "mcalder", "pass": "granite+moss+91", "uris": ["https://git.quarry.example"]},
  {"name": "Cinder Cloud", "user": "mira@larkspur.example", "pass": "ember.drift.204", "uris": ["https://console.cinder.example"]},
  {"name": "Otis Varga Trio tickets", "user": "mira.calder", "pass": "small-hours-radio", "uris": ["https://tickets.otisvarga.example"]},
  {"name": "Home router", "user": "admin", "pass": "lighthouse-4410", "uris": ["http://192.168.1.1"]},
  {"name": "Vienna library", "user": "M-208841", "pass": "reading-room-6", "uris": ["https://bibliothek.wien.example"]},
  {"type": "note", "name": "Wi-Fi at the studio", "text": "Network: Larkspur-Studio\nPassword: violet-ferry-2207"}
]
EOF
}

vault_config() {
    # Autofill on (typing into the form needs [type]); the sandbox's vault
    # config keeps [fill] off. The window tiles (the float's centring is off
    # on the nested Hyprland).
    printf '%s\n' '[window]' 'window = "tile"' '[type]' 'enable = true' 'delay_ms = 120' \
        '[autofill]' 'enable = true' 'accessibility = true' 'totp = "off"' 'suggest_after = 0' \
        >>"$SPECTRA_VAULT_CONFIG"
}

# The at-spi2-core directory (accessibility.conf, at-spi2-registryd).
_vault_atspi() {
    [ -n "${DEMO_ATSPI:-}" ] && echo "$DEMO_ATSPI" && return
    local d IFS=:
    for d in ${GI_TYPELIB_PATH:-}; do
        case $d in */*-at-spi2-core-*/lib/girepository-1.0)
            echo "${d%/lib/girepository-1.0}"
            return
            ;;
        esac
    done
}

#   vault_up <runtime dir> <epoch>
vault_up() {
    local rt=$1 atspi w _
    # The private accessibility bus and its registry; org.a11y.Bus on the
    # session bus points at it.
    atspi=$(_vault_atspi)
    [ -n "$atspi" ] || {
        echo "record: no at-spi2-core (DEMO_ATSPI)" >&2
        return 1
    }
    dbus-daemon --config-file="$atspi/share/defaults/at-spi2/accessibility.conf" --nofork \
        --print-address=3 3>"$rt/a11y.addr" 2>"$rt/a11y-bus.log" &
    for _ in $(seq 50); do
        [ -s "$rt/a11y.addr" ] && break
        sleep 0.1
    done
    VAULT_A11Y=$(head -1 "$rt/a11y.addr")
    python3 "$here/vault_a11y.py" "$VAULT_A11Y" 2>"$rt/a11y-switch.log" &
    [ -z "${DEMO_VAULT_PROBE:-}" ] || dbus-monitor --address "$VAULT_A11Y" >"$rt/a11y-monitor.log" 2>&1 &
    AT_SPI_BUS_ADDRESS=$VAULT_A11Y "$atspi/libexec/at-spi2-registryd" --use-gnome-session=false \
        >"$rt/a11y-registry.log" 2>&1 &

    mkdir -p "$rt/vw"
    (cd "$rt/vw" && env DATA_FOLDER="$rt/vw" ROCKET_ADDRESS=127.0.0.1 ROCKET_PORT=$vault_port \
        WEB_VAULT_ENABLED=false SIGNUPS_ALLOWED=true SIGNUPS_VERIFY=false \
        I_REALLY_WANT_VOLATILE_STORAGE=true LOG_LEVEL=error vaultwarden >"$rt/vaultwarden.log" 2>&1) &
    for _ in $(seq 100); do
        curl -fs "http://127.0.0.1:$vault_port/alive" >/dev/null 2>&1 && break
        sleep 0.1
    done
    vault_items >"$rt/vault-items.json"
    "${DEMO_VW_REGISTER:-vw_register}" "http://127.0.0.1:$vault_port" "$vault_email" "$vault_master" \
        "$rt/vault-items.json" >"$rt/vw-register.log" 2>&1
    [ ! -d "$repo/apps/vault/shell" ] || export SPECTRA_VAULT_SHELL=${SPECTRA_VAULT_SHELL:-$repo/apps/vault/shell}
    # The vault types a key (the Tab between user name and password) with a
    # fresh `wtype -k`, whose key the nested Hyprland drops before the client
    # has its keymap: the service's wtype waits a moment first.
    w=$(command -v wtype)
    mkdir -p "$rt/vault-path"
    # shellcheck disable=SC2016 # the shim's own $1 and $@
    printf '#!/bin/sh\n[ "$1" = -k ] && exec %s -s 150 "$@"\nexec %s "$@"\n' "$w" "$w" >"$rt/vault-path/wtype"
    chmod +x "$rt/vault-path/wtype"
    # Signing in starts the service and unlocks the account.
    printf '%s\n' "$vault_master" | PATH="$rt/vault-path:$PATH" AT_SPI_BUS_ADDRESS=$VAULT_A11Y \
        "${fake[@]}" ${DEMO_VAULT_PROBE:+SPECTRA_VAULT_FILL_DEBUG=1} \
        spectra-vault login "http://127.0.0.1:$vault_port" "$vault_email" --name Personal \
        >"$rt/vault-login.log" 2>&1
}

#   vault_windows <runtime dir>
vault_windows() {
    local rt=$1
    # A keyboard on the seat for the whole run (it only waits): without one
    # Hyprland gives no window the keyboard focus, so GTK reports no focused
    # field on the accessibility bus.
    wtype -s 3600000 -k Shift_L >/dev/null 2>&1 &
    "${fake[@]}" spectra-vault app open >"$rt/vault-app.log" 2>&1
    sleep 2
    # GTK follows Spectra's theme as in an installed session: theming's gtk
    # target (servers.sh) and its @import in gtk-3.0/gtk.css, read at start.
    local gtk=$XDG_STATE_HOME/spectra/theming/gtk.css _
    mkdir -p "$XDG_CONFIG_HOME/gtk-3.0"
    printf '@import url("file://%s");\n' "$gtk" >"$XDG_CONFIG_HOME/gtk-3.0/gtk.css"
    for _ in $(seq 50); do
        [ -s "$gtk" ] && break
        sleep 0.1
    done
    [ -s "$gtk" ] || {
        echo "record: theming wrote no gtk.css (the sign-in page would not follow the theme)" >&2
        return 1
    }
    # The sign-in page tiles alone on workspace 5 (stage.sh's window rule).
    # NO_AT_BRIDGE: NixOS sets it without its at-spi2-core service (the VM).
    env -u NO_AT_BRIDGE AT_SPI_BUS_ADDRESS="$VAULT_A11Y" GNOME_ACCESSIBILITY=1 GTK_A11Y=atspi \
        GDK_BACKEND=wayland GTK_THEME=Adwaita GTK_USE_PORTAL=0 GIO_USE_VFS=local \
        python3 "$here/login_form.py" >"$rt/login-form.log" 2>&1 &
    VAULT_FORM_PID=$!
    sleep 1.5
}

# The Passwords window, a login with a TOTP open in its detail.
vault_show_app() {
    hypr dispatch 'hl.dsp.focus({ window = "class:spectra-vault" })'
    sleep 0.4
    wtype -s 150 -d 120 jjjjjj
}

# The sign-in page on its workspace; its user name field takes the focus
# (the bubble opens under it). DEMO_BUBBLE_DELAY=<s>: the field takes it that
# much later, as a slow runner maps the bubble late (to check the await).
vault_focus_form() {
    ws 5
    sleep 0.8
    hypr dispatch 'hl.dsp.focus({ window = "class:northwind" })'
    sleep 0.3
    if [ -n "${DEMO_BUBBLE_DELAY:-}" ]; then
        (sleep "$DEMO_BUBBLE_DELAY" && kill -USR1 "$VAULT_FORM_PID") &
    else
        kill -USR1 "$VAULT_FORM_PID"
    fi
    [ -z "${DEMO_VAULT_PROBE:-}" ] || (sleep 1.5 && {
        dbus-send --bus="$VAULT_A11Y" --print-reply --dest=org.freedesktop.DBus / org.freedesktop.DBus.ListNames
        dbus-send --bus="$VAULT_A11Y" --print-reply --dest=org.a11y.atspi.Registry \
            /org/a11y/atspi/accessible/root org.a11y.atspi.Accessible.GetChildren
        dbus-send --bus="$VAULT_A11Y" --print-reply --dest=org.a11y.atspi.Registry \
            /org/a11y/atspi/registry org.a11y.atspi.Registry.GetRegisteredEvents
        hyprctl -i "$HYPRLAND_INSTANCE_SIGNATURE" activewindow
        hyprctl -i "$HYPRLAND_INSTANCE_SIGNATURE" devices
    } >"$DEMO_RT/a11y-probe.log" 2>&1 || true) &
}

# The autofill bubble is up (its layer mapped; a slow runner maps it seconds
# late): the story waits for it, up to 10 s (scenario.sh's await).
vault_bubble() { await 10 "the autofill bubble" layer_at spectra-vault-autofill; }

# The pointer picks the bubble's first login (its row sits ~74 px under the
# top of the bubble's layer, which Hyprland lists), and the vault types it
# into the page.
vault_pick() {
    local x y
    vault_bubble
    read -r x y <<<"$AWAITED"
    ptr_glide "$((x + 150))" "$((y + 74))" 1000
    sleep 1.4
    ptr_click
}

# DEMO_SCENARIO=vault: the Passwords window, the form, the bubble, the fill.
scenario_vault() {
    at 1.0
    ws 4
    vault_show_app
    at 4.0
    frame vault-passwords
    at 5.0
    vault_focus_form
    if [ -n "${DEMO_VAULT_PROBE:-}" ]; then
        {
            hyprctl -i "$HYPRLAND_INSTANCE_SIGNATURE" activewindow
            AT_SPI_BUS_ADDRESS=$VAULT_A11Y python3 -c 'import gi; gi.require_version("Atspi", "2.0")
from gi.repository import Atspi
d = Atspi.get_desktop(0)
print("apps:", d.get_child_count())
for i in range(d.get_child_count()):
    a = d.get_child_at_index(i); print(" ", a.get_name(), a.get_process_id())'
        } >"$DEMO_RT/vault-probe.log" 2>&1 || true
    fi
    at 7.5
    frame vault-bubble
    at 8.0
    hyprctl -i "$HYPRLAND_INSTANCE_SIGNATURE" layers >"$DEMO_RT/vault-layers.log" 2>&1
    vault_pick
    at 10.0
    frame vault-pointer
    at 14.0
    frame vault-filled
    hyprctl -i "$HYPRLAND_INSTANCE_SIGNATURE" clients >"$DEMO_RT/vault-clients.log" 2>&1
    local f
    for f in "$XDG_STATE_HOME"/spectra/vault/*.log; do
        [ ! -f "$f" ] || cp "$f" "$DEMO_RT/vault-${f##*/}"
    done
    at 15.0
}
