# shellcheck shell=bash
# The demo's desk, sourced by tools/demo/record: generated wallpapers, fake
# app entries, the weather cache and the config. Everything invented or drawn
# here; no picture comes from outside the repo.

# Abstract wallpapers: soft colour fields from a few blurred discs, drawn
# small and scaled up (smooth, and fast). Fixed shapes: same pixels every run.
#   wall <file> <base> <colour x y r>...
wall() {
    local file=$1 base=$2
    shift 2
    local draw=()
    while [ $# -ge 4 ]; do
        draw+=(-fill "$1" -draw "circle $2,$3 $(($2 + $4)),$3")
        shift 4
    done
    magick -size 480x270 "xc:$base" "${draw[@]}" -blur 0x48 \
        -resize 1920x1080 -depth 8 "$file"
}

make_wallpapers() {
    local d=$1
    mkdir -p "$d"
    wall "$d/1-dusk.png" '#0b0d1f' '#4b2a8c' 110 70 120 '#14607a' 380 210 130 '#2a1650' 300 40 90
    wall "$d/2-ember.png" '#1a0b12' '#a3342a' 90 220 140 '#c9762b' 400 60 110 '#5c1840' 250 140 90
    wall "$d/3-dawn.png" '#f4ece2' '#f6b8a0' 100 80 130 '#a9cdeb' 390 200 140 '#f3dca8' 260 250 90
    wall "$d/4-moss.png" '#08130f' '#1f6b4a' 360 80 130 '#4f7a1f' 90 210 120 '#0f3b40' 240 20 90
}

# Desktop entries (Exec=true: launching one does nothing), icons from the
# icon theme on XDG_DATA_DIRS.
#   id|Name|Icon|Categories|Comment
apps() {
    cat <<'EOF'
firefox|Firefox|firefox|Network;WebBrowser;|Browse the web
kitty|kitty|kitty|System;TerminalEmulator;|Fast, GPU-based terminal
code|Visual Studio Code|visual-studio-code|Development;IDE;|Code editing
vesktop|Vesktop|vesktop|Network;InstantMessaging;|Chat with friends
steam|Steam|steam|Game;|Play games
org.gnome.Nautilus|Files|org.gnome.Nautilus|System;FileManager;|Browse files
obsidian|Obsidian|obsidian|Office;TextEditor;|Notes
org.gimp.GIMP|GIMP|gimp|Graphics;2DGraphics;|Edit pictures
blender|Blender|blender|Graphics;3DGraphics;|3D creation
thunderbird|Thunderbird|thunderbird|Network;Email;|Read mail
spectra-music|Spectra Music|multimedia-audio-player|Audio;Music;Player;|Your music
org.gnome.Calculator|Calculator|org.gnome.Calculator|Utility;Calculator;|Arithmetic
EOF
}

make_apps() {
    local d=$1/applications id name icon cats comment
    mkdir -p "$d"
    while IFS='|' read -r id name icon cats comment; do
        printf '[Desktop Entry]\nType=Application\nName=%s\nComment=%s\nIcon=%s\nExec=true\nCategories=%s\nStartupWMClass=%s\n' \
            "$name" "$comment" "$icon" "$cats" "$id" >"$d/$id.desktop"
    done < <(apps)
}

# A weather report cached as if fetched at <epoch>: the module shows it and
# fetches nothing for refresh_min (there is no network in the sandbox anyway).
make_weather() {
    python3 - "$1" "$2" <<'EOF'
import json, sys, time
path, now = sys.argv[1], int(sys.argv[2])
temps = [3, 3, 4, 5, 6, 7, 7, 8, 8, 7, 6, 5, 4, 4, 3, 3, 2, 2, 2, 1, 1, 1, 0, 0]
conds = ["cloudy"] * 3 + ["clear"] * 6 + ["cloudy"] * 6 + ["rain"] * 4 + ["cloudy"] * 5
hourly = []
for i in range(24):
    t = time.gmtime(now + i * 3600)
    hourly.append({"time": time.strftime("%Y-%m-%dT%H:00", t), "condition": conds[i],
                   "temp_c": float(temps[i]), "precip": [0, 0, 5, 10, 40, 60][i % 6]})
daily = []
for i, (c, hi, lo) in enumerate([("clear", 8, 0), ("rain", 6, 2), ("cloudy", 5, -1),
                                 ("snow", 1, -3), ("clear", 4, -2), ("cloudy", 6, 1), ("clear", 7, 0)]):
    d = time.strftime("%Y-%m-%d", time.gmtime(now + i * 86400))
    daily.append({"date": d, "condition": c, "high_c": float(hi), "low_c": float(lo),
                  "sunrise": d + "T07:31", "sunset": d + "T16:02"})
cache = {"key": "coords:48.2,16.4", "location": {"lat": 48.2, "lon": 16.4, "name": "Vienna"},
         "located_at": now, "fetched_at": now,
         "report": {"current": {"condition": "clear", "is_day": True, "temp_c": 6.0,
                                "feels_like_c": 3.0, "humidity": 71, "wind_kmh": 12.0},
                    "hourly": hourly, "daily": daily}}
json.dump(cache, open(path, "w"))
EOF
}

make_config() {
    cat >"$1" <<EOF
[bar]
entries = ["workspaces", "spacer", "tray", "privacy", "modes", "clock", "audio"]

[wallpaper]
dir = "$2"
default = "1-dusk.png"

[theme]
source = "wallpaper"

[notifications]
enable = true

[weather]
enable = true
location = "48.2,16.4"
name = "Vienna"

[weather.widget]
place = "dock"
dock = "card"
position = "top-right"

[media.widget]
place = "dock"
dock = "card"
position = "bottom-right"

[sharing.indicator]
frame_monitors = "all"

[music]
enable = false

[home]
enable = false

[lock]
entries = ["clock", "date", "media", "weather", "password"]

[screenshot]
enable = false

[record]
enable = false

[brightness]
enable = false
EOF
}
