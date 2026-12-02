#!/usr/bin/env bash
# A fresh install, all in the UI: no music config at all, empty
# state; a local navidrome; a throwaway gnome-keyring on the private bus;
# the built spectra-music service and the real music app (onboard.qml) on a
# private Xvfb: it must open on Add account, test, add, and fill the
# library. Prints the ONBOARD lines.
# Never the user's service, servers or keyring: run it under
# dbus-run-session with the session's display variables unset:
#   env -u WAYLAND_DISPLAY -u DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE \
#     nix shell --inputs-from . nixpkgs#navidrome nixpkgs#ffmpeg nixpkgs#curl \
#       nixpkgs#dbus nixpkgs#gnome-keyring -c dbus-run-session -- \
#       nix develop -c tools/music-accounts-test/onboard.sh
# Needs SPECTRA_MUSIC_BIN (a built spectra-music), else target/debug.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
bin=${SPECTRA_MUSIC_BIN:-$repo/target/debug/spectra-music}
[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ] || {
    echo "onboard.sh: run under dbus-run-session" >&2
    exit 1
}
t=$(mktemp -d "${TMPDIR:-/tmp}/lco.XXXX")
pids=()
cleanup() {
    for p in "${pids[@]}"; do kill "$p" 2>/dev/null || true; done
    wait 2>/dev/null || true
    rm -r -- "$t"
}
trap cleanup EXIT
mkdir -p "$t/music" "$t/nd" "$t/run" "$t/state" "$t/cfg" "$t/data"
chmod 700 "$t/run"
for i in $(seq 6); do
    ffmpeg -loglevel error -f lavfi -i "anullsrc=r=8000:cl=mono" -t 1 -metadata title="Track $i" \
        -metadata artist="Artist $i" -metadata album="Album $i" "$t/music/t$i.mp3"
done
navidrome --datafolder "$t/nd" --musicfolder "$t/music" --address 127.0.0.1 --port 14546 >"$t/nd.log" 2>&1 &
pids+=($!)
for _ in $(seq 60); do
    curl -s -o /dev/null 127.0.0.1:14546/ping && break
    sleep 0.5
done
curl -s -X POST -H 'content-type: application/json' -d '{"username":"admin","password":"pw-onboard"}' \
    127.0.0.1:14546/auth/createAdmin >/dev/null
sleep 5
common=(HOME="$t" PATH="$PATH" LANG="${LANG:-C.UTF-8}" XDG_RUNTIME_DIR="$t/run"
    XDG_STATE_HOME="$t/state" XDG_CONFIG_HOME="$t/cfg" XDG_CACHE_HOME="$t/cache" XDG_DATA_HOME="$t/data"
    SPECTRA_SOCKET="$t/run/s" SPECTRA_MUSIC=/nonexistent
    DBUS_SESSION_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS")
# A throwaway keyring on the private bus (a throwaway password, unlocked).
printf 'onboard' | env -i "${common[@]}" gnome-keyring-daemon --unlock --components=secrets --daemonize >"$t/gkr.env" 2>"$t/gkr.log"
env -i "${common[@]}" SPECTRA_MPV_ARGS=--ao=null "$bin" serve >"$t/svc.log" 2>&1 &
pids+=($!)
for _ in $(seq 40); do
    [ -S "$t/run/s-music" ] && break
    sleep 0.25
done
exec 3<>"$t/display"
Xvfb -displayfd 3 -screen 0 1600x1000x24 -nolisten tcp -nolisten unix >"$t/xvfb.log" 2>&1 &
pids+=($!)
for _ in $(seq 50); do
    [ -s "$t/display" ] && break
    sleep 0.1
done
exec 3>&-
log=$(env -i "${common[@]}" DISPLAY=":$(tr -dc 0-9 <"$t/display")" QT_QPA_PLATFORM=xcb LIBGL_ALWAYS_SOFTWARE=1 \
    ONBOARD_URL="http://127.0.0.1:14546" SPECTRA_FONT_DIR="${SPECTRA_FONT_DIR:-$repo/shell/assets/fonts}" \
    timeout 150 qs -p "$here/onboard.qml" 2>&1) || true
grep -E "ONBOARD|TypeError|ReferenceError" <<<"$log" | sed 's/.*ONBOARD/ONBOARD/'
echo "--- accounts.json"
sed -E 's/"url": *"[^"]*"/"url": "…"/' "$t/state/spectra/music/accounts.json" 2>/dev/null || echo "(none)"
echo "--- service log"
grep -v '^$' "$t/svc.log" | tail -8
# The keyring daemon (ours, on the private bus) goes with the bus.
grep -q "ONBOARD DONE" <<<"$log"
