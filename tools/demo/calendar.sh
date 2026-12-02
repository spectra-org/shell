# shellcheck shell=bash disable=SC2154
# (repo, here and fake come from tools/demo/record.)
# The demo's calendar part, sourced by tools/demo/record: a throwaway
# radicale on 127.0.0.1 with two invented calendars and a week of invented
# events (calendar_events.py), the spectra-calendar service on it
# (password_file), the widget docked beside the weather and the media card,
# and the Calendar window (week view) on workspace 3.

calendar_port=15232

calendar_config() {
    local rt=$XDG_RUNTIME_DIR
    printf '%s\n' "demo-calendar-pw" >"$rt/calendar-pw"
    cat >"$rt/calendar.toml" <<EOF
enable = true
refresh_min = 240
week_start = "monday"
time_format = "24h"
[widget]
place = "dock"
dock = "card"
position = "top-right"
size = "s"
height = 300
view = "agenda"
[window]
view = "week"
window = "tile"
[[accounts]]
name = "Personal"
url = "http://127.0.0.1:$calendar_port/demo/"
username = "demo"
password_file = "$rt/calendar-pw"
EOF
    export SPECTRA_CALENDAR_CONFIG=$rt/calendar.toml
    [ -e "$(dirname "$SPECTRA_CALENDAR")/../share/spectra-calendar/shell/calendar-app.qml" ] ||
        [ ! -d "$repo/apps/calendar/shell" ] || export SPECTRA_CALENDAR_SHELL_DIR=$repo/apps/calendar/shell
}

calendar_up() {
    local rt=$1 store=$1/radicale
    python3 "$here/calendar_events.py" "$store" demo
    radicale --server-hosts "127.0.0.1:$calendar_port" --auth-type none \
        --storage-filesystem-folder "$store" --logging-level warning >"$rt/radicale.log" 2>&1 &
    for _ in $(seq 100); do
        curl -s -o /dev/null "127.0.0.1:$calendar_port/" && break
        sleep 0.2
    done
    "${fake[@]}" spectra-calendar serve >"$rt/calendar.log" 2>&1 &
    for _ in $(seq 50); do
        spectra-calendar status >/dev/null 2>&1 && break
        sleep 0.2
    done
    spectra-calendar sync >/dev/null 2>&1 || true
}

calendar_windows() {
    "${fake[@]}" spectra-calendar app open >"$XDG_RUNTIME_DIR/calendar-app.log" 2>&1 || true
}

# DEMO_SCENARIO=calendar: the desktop with the widget, then the window.
scenario_calendar() {
    at 1.0
    ws 5
    at 3.0
    frame calendar-widget
    {
        hyprctl -i "$HYPRLAND_INSTANCE_SIGNATURE" clients
        hyprctl -i "$HYPRLAND_INSTANCE_SIGNATURE" layers
        spectra status
    } >"$DEMO_RT/calendar-check.log" 2>&1
    ws 3
    at 5.5
    frame calendar-window
    ws 2
    at 8.0
    frame music-window
    at 9.0
}
