#!/usr/bin/env bash
# The accounts manager through the real path: a local
# navidrome (generated tracks, ALBUMS albums) behind toxiproxy (LATENCY ms a
# reply, so a sync takes seconds), the built spectra-music service on a temp
# socket and temp dirs, and the real music app (live.qml) on a private Xvfb
# pressing Test connection and Sync all / Stop. Prints the LIVE lines.
# Never the user's service, servers or keyring; no D-Bus session bus but a
# private one (run it under dbus-run-session with the session's display
# variables unset).
#   env -u WAYLAND_DISPLAY -u DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE \
#     nix shell --inputs-from . nixpkgs#navidrome nixpkgs#toxiproxy nixpkgs#ffmpeg \
#       nixpkgs#curl nixpkgs#dbus -c dbus-run-session -- nix develop -c tools/music-accounts-test/live.sh
# Needs SPECTRA_MUSIC_BIN (a built spectra-music), else target/debug.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
bin=${SPECTRA_MUSIC_BIN:-$repo/target/debug/spectra-music}
albums=${ALBUMS:-120}
latency=${LATENCY:-150}
t=$(mktemp -d "${TMPDIR:-/tmp}/lcm.XXXX")
pids=()
cleanup() {
    for p in "${pids[@]}"; do kill "$p" 2>/dev/null || true; done
    wait 2>/dev/null || true
    rm -r -- "$t"
}
trap cleanup EXIT
mkdir -p "$t/music" "$t/nd" "$t/run" "$t/state" "$t/cfg"
for i in $(seq "$albums"); do
    ffmpeg -loglevel error -f lavfi -i "anullsrc=r=8000:cl=mono" -t 1 -metadata title="Track $i" \
        -metadata artist="Artist $((i % 20))" -metadata album="Album $i" "$t/music/t$i.mp3"
done
navidrome --datafolder "$t/nd" --musicfolder "$t/music" --address 127.0.0.1 --port 14536 >"$t/nd.log" 2>&1 &
pids+=($!)
for _ in $(seq 60); do
    curl -s -o /dev/null 127.0.0.1:14536/ping && break
    sleep 0.5
done
curl -s -X POST -H 'content-type: application/json' -d '{"username":"admin","password":"pw-live"}' \
    127.0.0.1:14536/auth/createAdmin >/dev/null
toxiproxy-server -host 127.0.0.1 -port 14538 >"$t/toxi.log" 2>&1 &
pids+=($!)
sleep 1
toxiproxy-cli -h 127.0.0.1:14538 create -l 127.0.0.1:14537 -u 127.0.0.1:14536 nd >/dev/null
toxiproxy-cli -h 127.0.0.1:14538 toxic add -t latency -a latency="$latency" nd >/dev/null
# Let navidrome finish its first scan.
sleep 6
printf '%s\n' "pw-live" >"$t/pw"
cat >"$t/music.toml" <<EOF
enable = true
refresh_min = 1440
[[accounts]]
name = "nd"
url = "http://127.0.0.1:14537"
username = "admin"
password_file = "$t/pw"
EOF
common=(HOME="$HOME" PATH="$PATH" LANG="${LANG:-C.UTF-8}" XDG_RUNTIME_DIR="$t/run"
    XDG_STATE_HOME="$t/state" XDG_CONFIG_HOME="$t/cfg" XDG_CACHE_HOME="$t/cache"
    SPECTRA_SOCKET="$t/run/s" SPECTRA_MUSIC_CONFIG="$t/music.toml" SPECTRA_MUSIC=/nonexistent
    DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-}")
env -i "${common[@]}" SPECTRA_MPV_ARGS=--ao=null "$bin" serve >"$t/svc.log" 2>&1 &
pids+=($!)
for _ in $(seq 40); do
    [ -S "$t/run/s-music" ] && break
    sleep 0.25
done
# A private display (tools/lib/xvfb.sh: 90+, never one in use).
. "$here/../lib/xvfb.sh"
xvfb_up 1600x1000x24 "$t/xvfb.log" || exit 1
pids+=($XVFB_PID)
log=$(env -i "${common[@]}" DISPLAY="$XVFB_DISPLAY" QT_QPA_PLATFORM=xcb LIBGL_ALWAYS_SOFTWARE=1 \
    LIVE_URL="http://127.0.0.1:14537" SPECTRA_FONT_DIR="${SPECTRA_FONT_DIR:-$repo/shell/assets/fonts}" \
    timeout 120 qs -p "$here/live.qml" 2>&1) || true
grep -E "LIVE|TypeError|ReferenceError" <<<"$log" | sed 's/.*LIVE/LIVE/'
echo "--- service log"
grep -v '^$' "$t/svc.log" | tail -12
grep -q "LIVE DONE" <<<"$log"
