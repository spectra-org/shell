#!/usr/bin/env bash
# The example plugins' state for the gallery (the docs site's Plugins page):
# runs the real daemon on a config that places them, with the command
# module and the process plugin running for real, opens both popouts and
# picks the process plugin's first connection, then writes
# state.plugins as the shell would get it to <out>/state.json.
#   tools/gallery/plugin-examples.sh <out> <spectra> <config.toml>
# Isolated: run in the Nix build sandbox (plugin-examples.nix) or inside
# tools/sandbox. Its own HOME (git repos made up here: ~/Projects for
# git-repos), runtime dir, a private D-Bus with no services and a fake
# Hyprland (socat, empty answers); every process it starts is stopped.
set -euo pipefail

out=${1:?usage: plugin-examples.sh <out> <spectra> <config.toml>}
bin=${2:?the spectra binary}
cfg=${3:?the config}
mkdir -p "$out"
out=$(cd "$out" && pwd)
rt=$(mktemp -d "${TMPDIR:-/tmp}/spectra-plugin-examples.XXXXXX")
pids=()
cleanup() {
    for p in "${pids[@]}"; do kill "$p" 2>/dev/null || true; done
    wait 2>/dev/null || true
    rm -rf "$rt"
}
trap cleanup EXIT

export HOME=$rt/home XDG_RUNTIME_DIR=$rt XDG_CONFIG_HOME=$rt/config XDG_STATE_HOME=$rt/state \
    XDG_CACHE_HOME=$rt/cache XDG_DATA_HOME=$rt/data SPECTRA_SOCKET=$rt/s SPECTRA_CONFIG=$cfg \
    SPECTRA_RFKILL=$rt/no-rfkill HYPRLAND_INSTANCE_SIGNATURE=gallery-fake
unset WAYLAND_DISPLAY DISPLAY DBUS_SESSION_BUS_ADDRESS
mkdir -p "$HOME/Projects" "$rt/remotes"

# git-repos' ~/Projects: changes, commits not pushed, both, and a clean one.
g() { git -c user.name=Example -c user.email=example@example.org -c init.defaultBranch=main "$@"; }
repo() {
    g init -q "$HOME/Projects/$1"
    echo "# $1" >"$HOME/Projects/$1/README.md"
    g -C "$HOME/Projects/$1" add README.md
    g -C "$HOME/Projects/$1" commit -q -m start
    g clone -q --bare "$HOME/Projects/$1" "$rt/remotes/$1.git"
    g -C "$HOME/Projects/$1" remote add origin "$rt/remotes/$1.git"
    g -C "$HOME/Projects/$1" fetch -q origin
    g -C "$HOME/Projects/$1" branch -q -u origin/main
}
ahead() { for i in $(seq "$2"); do
    echo "$i" >>"$HOME/Projects/$1/notes.txt"
    g -C "$HOME/Projects/$1" add notes.txt
    g -C "$HOME/Projects/$1" commit -q -m "step $i"
done; }
changed() { for i in $(seq "$2"); do echo "draft" >"$HOME/Projects/$1/draft-$i.md"; done; }
for r in website dotfiles thesis game; do repo "$r"; done
changed website 3
ahead dotfiles 2
changed thesis 1
ahead thesis 1

# A fake Hyprland: the daemon needs one.
mkdir -p "$rt/hypr/$HYPRLAND_INSTANCE_SIGNATURE"
printf '#!/bin/sh\ndd bs=256 count=1 >/dev/null 2>&1\necho "[]"\n' >"$rt/hypr.sh"
chmod +x "$rt/hypr.sh"
socat UNIX-LISTEN:"$rt/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket.sock",fork EXEC:"$rt/hypr.sh" 2>/dev/null &
pids+=($!)
socat UNIX-LISTEN:"$rt/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock",fork SYSTEM:'sleep 600' 2>/dev/null &
pids+=($!)

# A private bus that activates nothing.
cat >"$rt/bus.conf" <<EOF
<busconfig>
  <type>session</type>
  <listen>unix:dir=$rt</listen>
  <auth>EXTERNAL</auth>
  <policy context="default">
    <allow send_destination="*" eavesdrop="true"/>
    <allow eavesdrop="true"/>
    <allow own="*"/>
  </policy>
</busconfig>
EOF
dbus-daemon --config-file="$rt/bus.conf" --nofork --print-address=3 3>"$rt/bus" &
pids+=($!)
for _ in $(seq 50); do
    [ -s "$rt/bus" ] && break
    sleep 0.1
done
DBUS_SESSION_BUS_ADDRESS=$(head -n 1 "$rt/bus")
export DBUS_SESSION_BUS_ADDRESS

"$bin" daemon >"$rt/daemon.log" 2>&1 &
pids+=($!)
for _ in $(seq 100); do
    [ -S "$SPECTRA_SOCKET" ] && break
    sleep 0.1
done
[ -S "$SPECTRA_SOCKET" ] || {
    echo "plugin-examples: the daemon did not start:" >&2
    tail -20 "$rt/daemon.log" >&2
    exit 1
}

plugins() { "$bin" plugin list --json; }
send() { (
    sleep 0.3
    printf '%s\n' "$1"
    sleep 0.5
) | socat - UNIX-CONNECT:"$SPECTRA_SOCKET" >/dev/null 2>&1 || true; }
# Waits up to 20 s for the jq test $1 on state.plugins.
until_state() {
    for _ in $(seq 100); do
        plugins | jq -e "$1" >/dev/null 2>&1 && return 0
        sleep 0.2
    done
    echo "plugin-examples: never $1" >&2
    plugins | jq -c . >&2 || true
    tail -20 "$rt/daemon.log" >&2
    exit 1
}

until_state '.modules["git-repos"].text != null and .modules["vpn-switch"].text != null and .qml["world-clock"] != null'
send '{"type":"plugin","op":"menu","name":"git-repos"}'
until_state '(.modules["git-repos"].rows | length) > 0'
send '{"type":"plugin","op":"menu","name":"vpn-switch"}'
until_state '(.modules["vpn-switch"].rows | length) > 0'
send '{"type":"plugin","op":"pick","name":"vpn-switch","row":0}'
until_state '.modules["vpn-switch"].state == "on" and any(.modules["vpn-switch"].rows[]; .checked)'
# A QML plugin is Running once the shell reports it loaded: there is no
# shell here, so the picture says what a loaded one says.
plugins | jq '.list |= map(if .look and .program == null then .health = "running" | .reason = "" else . end)' >"$out/state.json"
grep -E "plugins|panicked" "$rt/daemon.log" | sed 's/^/daemon: /' >&2 || true
