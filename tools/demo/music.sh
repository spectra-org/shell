# shellcheck shell=bash disable=SC2154
# (repo, here and fake come from tools/demo/record.)
# The demo's music part, sourced by tools/demo/record: a throwaway navidrome
# on 127.0.0.1 with the gallery's invented library (tools/gallery/pages/
# FakeMusic.qml: twelve albums, its covers), silent tracks generated at run
# time, the spectra-music service on it (password_file, no audio out, no
# lyrics lookups) and the Music window on workspace 2.

music_port=14533

# The library: album|artist|year|cover|track titles (comma-separated).
music_albums() {
    cat <<'EOF'
Glass Harbour|Low Tide Choir|2025|1|Undertow Bells,Lanterns in the Shallows,Salt on the Wires,Ferryman's Waltz,Glass Harbour,Night Pilots,Low Light Signal,Driftwood Choir,The Last Ferry
Paper Satellites|Mira Calder|2024|2|Paper Satellites,Orbit for Two,Kitchen Light,Signal Flare,Small Planets,Carbon Copy
Small Hours Radio|Otis Varga Trio|2023|3|Small Hours Radio,Blue Dial,Night Shift Waltz,Static Bloom,Last Call
Concrete Bloom|Pale Cartographers|2025|4|Concrete Bloom,Map of the Rain,Overpass,Weeds in the Cracks,Grey Garden
Hollow Orchard|Saskia Ren|2022|5|Tidewater Hymn,Hollow Orchard,Apple Smoke,The Long Field,Winter Fruit,Bare Branches
Afterimage|Kalle Brandt|2021|6|Afterimage,Shutter,Long Exposure,Darkroom,Contact Sheet
Velvet Arithmetic|Juno & the Fathoms|2025|7|Velvet Arithmetic,Sum of Tides,Fractions,Carry the One,Deep Division
Slow Weather|Ida Morrow|2020|8|Midnight Ferry Song,Slow Weather,Barometer,Fog Bank,Clear by Noon
Northbound Static|The Quiet Engines|2025|5|Static Lullaby,Northbound,Engine Room,Frost on the Rails,Junction
Lumen Drift|Northern Arc|2024|2|Lumen Drift,Aurora Line,Polar Night,Magnetic North
Copper Sun Motel|The Dunewalkers|2025|7|Copper Sun Motel,Vacancy,Route Nine,Neon Cactus,Checkout Time
Kites Over Linz|Fennel Lake|2023|3|Kites Over Linz,Danube Morning,Paper Tails,Updraft
EOF
}

music_config() {
    local rt=$XDG_RUNTIME_DIR
    printf '%s\n' "demo-music-pw" >"$rt/music-pw"
    cat >"$rt/music.toml" <<EOF
enable = true
refresh_min = 1440
window = "tile"
home = ["newest", "starred", "random"]
[layout]
now_playing = "bar"
[autoplay]
enable = false
[lyrics]
online = false
[[accounts]]
name = "home"
url = "http://127.0.0.1:$music_port"
username = "demo"
password_file = "$rt/music-pw"
EOF
    export SPECTRA_MUSIC_CONFIG=$rt/music.toml
    # A cargo build has the app's QML in the tree, not beside the binary.
    [ -e "$(dirname "$SPECTRA_MUSIC")/../share/spectra-music/shell/music-app.qml" ] ||
        [ ! -d "$repo/apps/music/shell" ] || export SPECTRA_MUSIC_SHELL_DIR=$repo/apps/music/shell
}

# Silent tracks (8 kHz mono, a few minutes each) tagged like the gallery's
# library, the gallery's covers as folder art; then navidrome and its scan.
music_up() {
    local rt=$1 lib=$1/music-lib nd=$1/navidrome album artist year cover titles t n i=0 pids
    mkdir -p "$lib" "$nd"
    while IFS='|' read -r album artist year cover titles; do
        i=$((i + 1))
        local d="$lib/$artist/$album"
        mkdir -p "$d"
        cp "$repo/tools/gallery/icons/covers/c$cover.png" "$d/cover.png"
        n=0 pids=()
        IFS=, read -r -a t <<<"$titles"
        for title in "${t[@]}"; do
            n=$((n + 1))
            ffmpeg -nostdin -loglevel error -f lavfi -i "anullsrc=r=8000:cl=mono" -t $((150 + (i * 37 + n * 23) % 170)) \
                -b:a 8k -metadata title="$title" -metadata artist="$artist" -metadata album_artist="$artist" \
                -metadata album="$album" -metadata date="$year" -metadata track="$n" -metadata genre="Indie" \
                "$d/$(printf '%02d' "$n") $title.mp3" &
            pids+=($!)
        done
        wait "${pids[@]}"
    done < <(music_albums)
    ND_SCANNER_SCHEDULE=0 ND_LASTFM_ENABLED=false ND_ENABLEINSIGHTSCOLLECTOR=false \
        ND_ENABLEEXTERNALSERVICES=false ND_COVERARTPRIORITY="cover.*, embedded" \
        navidrome --datafolder "$nd" --musicfolder "$lib" --address 127.0.0.1 --port "$music_port" \
        >"$rt/navidrome.log" 2>&1 &
    for _ in $(seq 100); do
        curl -s -o /dev/null "127.0.0.1:$music_port/ping" && break
        sleep 0.2
    done
    curl -s -X POST -H 'content-type: application/json' -d '{"username":"demo","password":"demo-music-pw"}' \
        "127.0.0.1:$music_port/auth/createAdmin" >/dev/null
    local q="u=demo&p=demo-music-pw&v=1.16.1&c=demo&f=json"
    for _ in $(seq 150); do
        curl -s "127.0.0.1:$music_port/rest/getAlbumList2?type=newest&size=50&$q" |
            grep -o '"coverArt"' | wc -l | grep -qx 12 && break
        sleep 0.2
    done
    # A few favourites for the Starred shelf.
    local id
    for id in $(curl -s "127.0.0.1:$music_port/rest/getAlbumList2?type=alphabeticalByName&size=50&$q" |
        python3 -c 'import json,sys
want = {"Glass Harbour", "Hollow Orchard", "Afterimage", "Velvet Arithmetic", "Copper Sun Motel"}
for a in json.load(sys.stdin)["subsonic-response"]["albumList2"]["album"]:
    if a["name"] in want: print(a["id"])'); do
        curl -s -o /dev/null "127.0.0.1:$music_port/rest/star?albumId=$id&$q"
    done
    "${fake[@]}" SPECTRA_MPV_ARGS=--ao=null spectra-music serve >"$rt/music.log" 2>&1 &
    for _ in $(seq 100); do
        spectra-music status 2>/dev/null | grep -q 'not running' || break
        sleep 0.2
    done
    spectra-music sync >/dev/null 2>&1 || true
}

music_windows() {
    "${fake[@]}" spectra-music app open >"$XDG_RUNTIME_DIR/music-app.log" 2>&1 || true
}

# DEMO_SCENARIO=music: the Music window on workspace 2.
scenario_music() {
    at 1.0
    ws 2
    at 3.0
    frame music-window
    at 4.0
}
