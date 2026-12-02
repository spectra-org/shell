# shellcheck shell=bash
# The demo's script, sourced by tools/demo/record: every step at a fixed
# second from the start of the recording, driven only through the demo
# daemon's CLI (typed into the terminal), qs ipc, hyprctl on the nested
# Hyprland, the fake player, the parts' helpers (music.sh, calendar.sh,
# vault.sh, tray.sh), the pointer (pointer.sh) and wtype.

# Waits until <second> after $DEMO_T0 (epoch ns); a step reached late is
# logged to late.txt (record checks it).
at() {
    local now target
    now=$(date +%s%N)
    target=$((DEMO_T0 + 10#${1/./} * 100000000))
    [ "$target" -gt "$now" ] || echo "$1 $(((now - target) / 1000000))" >>"$DEMO_RT/late.txt"
    [ "$target" -gt "$now" ] && sleep "$(printf '%d.%09d' $(((target - now) / 1000000000)) $(((target - now) % 1000000000)))"
    [ -z "${2:-}" ] || echo "demo: ${1}s $2" >&2
}

hypr() { hyprctl -i "$HYPRLAND_INSTANCE_SIGNATURE" "$@" >/dev/null; }
ws() { hypr dispatch "hl.dsp.focus({ workspace = $1 })"; }
# Marks a key frame, cut from the capture after the recording (--frames).
frame() { [ -z "${DEMO_FRAMES:-}" ] || echo "$((($(date +%s%N) - DEMO_T0) / 1000000)) $1" >>"$DEMO_RT/frames.txt"; }
launcher() { qs ipc -p "$DEMO_SHELL/shell.qml" call launcher toggle; }
# One keyboard for a whole burst (text, -k keys, -s pauses in ms), in the
# background: a second virtual keyboard in a row loses keys on Hyprland.
burst() { wtype -s 400 -d 110 "$@" & }
# A command typed into the terminal at a person's pace, then Enter.
#   term <command> [ms per key]
term() {
    hypr dispatch 'hl.dsp.focus({ window = "class:kitty" })'
    wtype -s 350 -d "${2:-75}" "$1" -s 300 -k Return &
}
notify() { python3 "$DEMO_HERE/notify.py" "$@"; }
player() {
    dbus-send --session --type=method_call --dest=org.mpris.MediaPlayer2.demo \
        /org/mpris/MediaPlayer2 "org.mpris.MediaPlayer2.Player.$1"
}

scenario() { "scenario_${DEMO_SCENARIO:-main}"; }

# DEMO_SCENARIO=smoke: a few seconds to check the stage.
scenario_smoke() {
    at 3.0
    frame smoke-desk
    ws 2
    at 5.0
    frame smoke-ws2
    ws 1
    at 6.5
}

# DEMO_SCENARIO=cli: the terminal and the pointer alone.
scenario_cli() {
    at 1.0
    ptr_glide 700 500 1500
    at 2.0
    {
        hyprctl -i "$HYPRLAND_INSTANCE_SIGNATURE" cursorpos
        hyprctl -i "$HYPRLAND_INSTANCE_SIGNATURE" getoption cursor:no_hardware_cursors
        hyprctl -i "$HYPRLAND_INSTANCE_SIGNATURE" devices
        env | grep CURSOR
    } >"$DEMO_RT/pointer-state.log" 2>&1
    frame cli-pointer
    at 3.0
    frame cli-pointer2
    term "spectra privacy"
    at 5.5
    term "spectra mode sharing on"
    at 9.0
    frame cli-sharing
    term "spectra mode sharing auto"
    at 12.0
    term "spectra wallpaper set ~/Pictures/Wallpapers/4-moss.png" 55
    at 17.0
    frame cli-moss
    at 18.0
}

# DEMO_SCENARIO=check: the sound scene and the lock alone.
scenario_check() {
    at 1.0
    frame check-desk
    sound_scene check-osd check-wheel
    at 8.0
    frame check-popout
    at 9.0
    ptr_away
    term "spectra lock"
    at 11.5
    burst hunter2 -s 1200 -k Return
    at 12.7
    frame check-lock
    at 16.0
}

# DEMO_SCENARIO=autofill (DEMO_PARTS=vault): Passwords and the sign-in page alone.
scenario_autofill() {
    at 1.0
    ws 4
    vault_show_app
    at 4.0
    frame autofill-passwords
    vault_focus_form
    at 7.0
    frame autofill-bubble
    vault_pick
    at 8.5
    frame autofill-pick
    at 11.0
    frame autofill-filled
    at 12.0
}

# The volume keys three times (the OSD), then the bar's audio entry: its
# popout by hover, the wheel over it; a key frame after each.
#   sound_scene <osd frame> <popout frame>
sound_scene() {
    volume_key up
    sleep 0.35
    volume_key up
    sleep 0.35
    volume_key up
    sleep 1.6
    frame "$1"
    ptr_glide "$AUDIO_X" "$AUDIO_Y" 800
    sleep 1.6
    ptr_scroll 3
    sleep 1.2
    frame "$2"
}
volume_key() { hypr dispatch "hl.dsp.global(\"spectra:volume_$1\")"; }
# The bar's audio entry at 1920x1080 (the last one, at the bar's bottom).
AUDIO_X=24 AUDIO_Y=1050

# The story, ~88 s. Times in tenths ("4.5" is 4.5 s), unique and rising;
# each moment holds ~3 s. The capture starts a little after "at 0" (record measures it).
scenario_main() {
    at 0.5 "the desktop: the terminal, the bar, calendar, weather and media in the dock"
    at 1.2
    term "spectra privacy"
    at 4.5
    frame 01-desktop

    at 5.0 "music"
    ws 2
    at 8.3
    frame 02-music
    at 9.0 "calendar"
    ws 3
    at 12.3
    frame 03-calendar

    at 13.0 "passwords"
    ws 4
    vault_show_app
    at 16.0
    frame 04-passwords
    at 16.5 "autofill: a sign-in page, the bubble under its field"
    vault_focus_form
    at 19.0
    frame 05-autofill-bubble
    at 19.3 "the pointer picks a login"
    vault_pick
    at 20.6
    frame 06-autofill-pick
    at 23.5
    frame 07-autofill-filled

    at 24.0 "notifications from several apps"
    ws 1
    ptr_away
    notif_burst
    at 28.3
    frame 08-notifications
    at 28.8 "the tray, grouped live"
    tray_group_on
    at 31.8
    frame 09-tray-grouped
    at 32.3 "a tray menu"
    tray_hover_menu
    at 34.8
    frame 10-tray-menu
    at 35.3 "a group opens"
    tray_open_group
    at 38.0
    frame 11-tray-group-open

    at 38.5 "the history, cleared"
    ptr_away
    at 40.0
    history
    history_browse
    at 42.5
    frame 12-history
    at 43.0
    history_clear_all
    at 45.5
    frame 13-history-cleared
    at 46.0
    ptr_away
    history

    at 47.0 "wallpaper picker: shell, terminal and borders follow live"
    launcher
    at 47.6
    burst ">wall "
    at 49.2
    picker_pick &
    at 51.4
    frame 14-picker-ember
    at 53.4
    frame 15-picker-dawn
    at 56.5
    frame 16-light

    at 57.0 "media"
    ptr_away
    player Next
    at 59.0
    frame 17-media

    at 59.5 "sound: the volume keys (the OSD), the bar's audio entry and its popout"
    sound_scene 18-volume-osd 19-audio-popout
    at 65.0
    ptr_away

    at 66.0 "sharing on from the terminal: a frame, notifications held"
    term "spectra mode sharing on"
    at 68.5
    term "spectra privacy"
    at 68.9
    notify Thunderbird thunderbird "Invoice #2041" "Your statement for November is ready"
    at 71.5
    frame 20-sharing
    at 72.0 "sharing off"
    term "spectra mode sharing auto"

    at 74.7 "a dark wallpaper from the terminal"
    term "spectra wallpaper set ~/Pictures/Wallpapers/4-moss.png" 55
    at 79.7
    frame 21-moss

    at 80.2 "lock"
    term "spectra lock"
    at 82.7
    burst hunter2 -s 1200 -k Return
    at 83.9
    frame 22-lock
    at 86.7
    frame 23-unlocked
    at 88.5 "end"
}

# The wallpaper picker by pointer (its strip at 1920x1080: the current
# picture centred, the next one to its right): ember, then dawn, previewed
# live; a double click on the centred one applies it.
picker_pick() {
    ptr_glide 1286 858 700
    sleep 0.9
    ptr_click
    sleep 2
    ptr_click
    sleep 1.8
    ptr_glide 984 858 500
    sleep 0.8
    ptr_dblclick
}
