# shellcheck shell=bash
# The recording's checks (151), sourced by tools/demo/record: a broken step
# fails the run instead of publishing a broken video. Each prints why and
# returns 1.

# The windows the parts open, on the nested Hyprland; up to 30 s, as a slow
# runner maps them late.
#   check_windows <class...>
check_windows() {
    local clients c missing i
    for i in $(seq 60); do
        missing=()
        clients=$(hyprctl -i "$HYPRLAND_INSTANCE_SIGNATURE" clients 2>/dev/null)
        for c in "$@"; do
            grep -q "^[[:space:]]*class: $c\$" <<<"$clients" || missing+=("$c")
        done
        [ ${#missing[@]} = 0 ] && return 0
        sleep 0.5
    done
    echo "record: check: no window of ${missing[*]}" >&2
    return 1
}

# The windows each part opens (kitty always).
#   part_windows <part...>
part_windows() {
    local p
    echo kitty
    for p in "$@"; do
        case $p in
        music) echo spectra-music ;;
        calendar) echo spectra-calendar ;;
        vault) echo spectra-vault northwind ;;
        esac
    done
}

# QML errors in the shell's log (warnings of the stage's missing hardware
# and services aside).
#   check_qs_log <qs.log>
check_qs_log() {
    local problems
    problems=$(grep -E 'ERROR|TypeError|ReferenceError|\.qml:[0-9]+' "$1" |
        grep -vE 'GlobalShortcut|global_shortcuts|UPower|upower' | head -20 || true)
    [ -z "$problems" ] && return 0
    printf 'record: check: qs reported:\n%s\n' "$problems" >&2
    return 1
}

# The processes the story needs still run at its end.
#   check_alive <name=pid...>
check_alive() {
    local a dead=()
    for a in "$@"; do
        kill -0 "${a#*=}" 2>/dev/null || dead+=("${a%%=*}")
    done
    [ ${#dead[@]} = 0 ] && return 0
    echo "record: check: ${dead[*]} died during the story" >&2
    return 1
}

# The scenario kept its times: "at" logs each step's delay (late.txt) and moves
# the rest of the story by it; one step later than DEMO_MAX_LATE_MS (default
# 5000) means the stage hung, not a busy runner.
#   check_late <late.txt>
check_late() {
    local max=${DEMO_MAX_LATE_MS:-5000} worst
    [ -s "$1" ] || return 0
    worst=$(sort -k2 -n -r "$1" | head -1)
    [ "${worst#* }" -le "$max" ] && return 0
    echo "record: check: step at ${worst% *} s ran ${worst#* } ms late (limit ${max} ms)" >&2
    return 1
}

# Every key frame shows something (not one flat colour), and each differs
# from the one before (the step it marks changed the screen).
#   check_frames <dir> <frames.txt>
check_frames() {
    local dir=$1 list=$2 name prev='' sd diff bad=0
    while read -r _ name; do
        [ -s "$dir/$name.png" ] || {
            echo "record: check: no frame $name" >&2
            bad=1
            continue
        }
        sd=$(magick "$dir/$name.png" -colorspace Gray -format '%[fx:standard_deviation]' info:)
        if awk -v s="$sd" 'BEGIN { exit !(s < 0.01) }'; then
            echo "record: check: frame $name is blank (deviation $sd)" >&2
            bad=1
        fi
        if [ -n "$prev" ]; then
            # RMSE, normalised: "1234 (0.0188)" on stderr.
            diff=$(magick compare -metric RMSE "$dir/$prev.png" "$dir/$name.png" null: 2>&1 | sed -n 's/.*(\(.*\)).*/\1/p')
            if awk -v d="${diff:-0}" 'BEGIN { exit !(d < 0.001) }'; then
                echo "record: check: frame $name is the same as $prev (the step changed nothing)" >&2
                bad=1
            fi
        fi
        prev=$name
    done <"$list"
    return "$bad"
}
