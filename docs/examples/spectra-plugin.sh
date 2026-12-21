# spectra-plugin.sh: helpers for a process plugin in POSIX sh (184, tier 3;
# the protocol: docs/plugins/protocol.md). Source it, then:
#   sp_hello <name> <version>            the first line; reads `welcome` back
#   sp_state <json fields>               e.g. sp_state '"text":"home","state":"on"'
#   sp_line <command module line>        a tier 1 JSON line as a state
#   sp_menu <row objects, comma joined>  each {"id","label","sub","icon","checked"}
#   sp_notify <summary> [body]           through Spectra's notifications (3 a minute)
#   sp_log <text>                        into the plugin's log
#   sp_health ok | sp_health fail <why>  a warning while it keeps running
#   sp_type <line>, sp_field <line> <key>   read a message from Spectra
#   sp_str <text>                        escape for a JSON string
# Writes go to stdout one line per printf: keep lines under 4 KiB so two
# writers (a watcher in the background and the input loop) never interleave.
# Reading is by sed, enough for Spectra's flat messages; use jq for more.

sp_str() {
    printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g; s/	/\\t/g' | tr -d '\r\n'
}

sp_send() {
    printf '%s\n' "$1"
}

sp_hello() {
    sp_send "{\"type\":\"hello\",\"name\":\"$(sp_str "$1")\",\"version\":\"$(sp_str "$2")\",\"api\":\"1\"}"
    IFS= read -r SP_WELCOME || exit 0
    case $(sp_type "$SP_WELCOME") in
    welcome) ;;
    *) exit 0 ;;
    esac
}

sp_state() {
    sp_send "{\"type\":\"state\",$1}"
}

sp_line() {
    sp_send "$(printf '%s' "$1" | sed 's/^{/{"type":"state",/')"
}

sp_menu() {
    sp_send "{\"type\":\"menu\",\"rows\":[$1]}"
}

sp_notify() {
    sp_send "{\"type\":\"notify\",\"summary\":\"$(sp_str "$1")\",\"body\":\"$(sp_str "${2:-}")\"}"
}

sp_log() {
    sp_send "{\"type\":\"log\",\"text\":\"$(sp_str "$1")\"}"
}

sp_health() {
    if [ "$1" = ok ]; then
        sp_send '{"type":"health","ok":true}'
    else
        sp_send "{\"type\":\"health\",\"ok\":false,\"reason\":\"$(sp_str "${2:-}")\"}"
    fi
}

sp_type() {
    sp_field "$1" type
}

# A string or a bare (number, bool) value of a top-level key.
sp_field() {
    printf '%s\n' "$1" | sed -n "s/.*\"$2\":\"\\([^\"]*\\)\".*/\\1/p; t; s/.*\"$2\":\\([^,}\"]*\\).*/\\1/p"
}
