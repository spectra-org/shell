#!/usr/bin/env bash
# The router with its first nodes (196) in a real shell: inside tools/sandbox
# a headless sway, a fake Hyprland, a private system bus with fake-radios
# (fake NetworkManager), and `spectra shell` with this tree's nodes. Fails
# unless `spectra graph` shows the network node running in qs and network@1
# and radios@1 live, or on a QML error in the log (the bar's status entry and
# the Wi-Fi settings page are on screen), or if a password a QML node sends
# to network@1 shows up on the daemon's socket.
#   nix develop -c tools/router-test/load.sh [seconds]   (a built spectra and
#   fake-radios: SPECTRA_BIN / FAKE_RADIOS, else $CARGO_TARGET_DIR/debug/…)
set -euo pipefail
. "$(dirname "$(readlink -f "$0")")/../lib/sandbox.sh"
sandbox_reexec "$0" "$@"

here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
repo=$(cd "$here/../.." && pwd)
secs=${1:-8}
target=${CARGO_TARGET_DIR:-$repo/target}
bin=${SPECTRA_BIN:-$target/debug/spectra}
fake=${FAKE_RADIOS:-$target/debug/examples/fake-radios}
for b in "$bin" "$fake"; do
    [ -x "$b" ] || {
        echo "router-load: missing $b (cargo build; cargo build -p spectra-radios --example fake-radios)" >&2
        exit 2
    }
done
rt=$(mktemp -d)

. "$repo/tools/plugins-qml-test/lib.sh"
start_sway "$rt" || exit 1
sig=router-fake
start_fake_hyprland "$rt" "$sig"

# A private system bus (no service activation) for the fake NetworkManager.
cat >"$rt/system.conf" <<XML
<busconfig>
  <type>system</type>
  <listen>unix:path=$rt/system_bus</listen>
  <auth>EXTERNAL</auth>
  <policy context="default">
    <allow send_destination="*" eavesdrop="true"/>
    <allow eavesdrop="true"/>
    <allow own="*"/>
  </policy>
</busconfig>
XML
dbus-daemon --config-file="$rt/system.conf" --nofork --nopidfile >"$rt/bus.log" 2>&1 &
for _ in $(seq 50); do
    [ -S "$rt/system_bus" ] && break
    sleep 0.1
done
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$rt/system_bus
"$fake" >"$rt/fake.log" 2>&1 &
sleep 1

# A probe node (an own process over socat): network@1 commands through the
# router to the QML node and back.
mkdir -p "$rt/nodes/probe"
cat >"$rt/nodes/probe/node.toml" <<TOML
name = "probe"
needs = ["network@1"]
process = "own"
always = true
exec = ["$rt/nodes/probe/probe.sh"]
TOML
cat >"$rt/nodes/probe/probe.sh" <<SH
#!/bin/sh
{
    echo '{"type":"router"}'
    echo '{"type":"register","node":"probe"}'
    sleep 3
    echo '{"type":"subscribe","node":"probe","contract":"network@1"}'
    echo '{"type":"command","node":"probe","contract":"network@1","id":1,"name":"scan","args":{"on":true}}'
    echo '{"type":"command","node":"probe","contract":"network@1","id":2,"name":"forget","args":{"name":"nope"}}'
    echo '{"type":"command","node":"probe","contract":"radios@1","id":3,"name":"block","args":{"radio":"wifi","blocked":true}}'
    sleep 600
} | socat - UNIX-CONNECT:"\$SPECTRA_SOCKET" >"$rt/probe.out"
SH
chmod +x "$rt/nodes/probe/probe.sh"

# A QML node in the same qs as the network node joins a secured network: its
# password must reach NetworkManager and never the daemon's socket. qs talks
# to the daemon through a tap that records every byte.
psk=sentinel-psk-4711
mkdir -p "$rt/nodes/probeqml"
cat >"$rt/nodes/probeqml/node.toml" <<TOML
name = "probeqml"
needs = ["network@1"]
process = "qs"
always = true
TOML
cat >"$rt/nodes/probeqml/Node.qml" <<QML
import QtQuick
import Spectra.Contracts

Network {
    property bool sent: false
    node: "probeqml"
    onStateChanged: if (!sent && state.networks.some(n => n.name === "Neighbour-5G")) {
        sent = true;
        connect("Neighbour-5G", "$psk").then(r => console.warn("probeqml: connect " + r.ok));
    }
}
QML
cat >"$rt/qs" <<SH
#!/bin/sh
SPECTRA_SOCKET=$rt/tap.sock exec $(command -v qs) "\$@"
SH
chmod +x "$rt/qs"
socat -v UNIX-LISTEN:"$rt/tap.sock",fork UNIX-CONNECT:"$SPECTRA_SOCKET" 2>"$rt/tap.log" &

# The bar's status entry and the Wi-Fi settings page: the consumers of network@1.
printf '\n[bar]\nentries = ["workspaces", "spacer", "status"]\n' >>"$SPECTRA_CONFIG"
WAYLAND_DISPLAY=$sock QT_QUICK_BACKEND=software SPECTRA_LOCK_PREVIEW=1 SPECTRA_NODES=$repo/nodes:$rt/nodes \
    HYPRLAND_INSTANCE_SIGNATURE=$sig "$bin" shell --qs "$rt/qs" --shell-dir "$repo/shell" \
    >"$rt/shell.log" 2>&1 &
sleep "$secs"
"$bin" settings wifi
sleep 2

fail=0
"$bin" graph || fail=1
g=$("$bin" graph --json 2>/dev/null || echo '{}')
check() {
    jq -e "$1" <<<"$g" >/dev/null || {
        echo "router-load: FAIL $2" >&2
        fail=1
    }
}
check '.nodes[] | select(.name == "network") | .status == "running"' "the network node is not running"
check '.nodes[] | select(.name == "shell") | .status == "running"' "the shell node is not registered"
check '.contracts[] | select(.id == "network@1") | .live' "network@1 is not live"
check '.contracts[] | select(.id == "radios@1") | .live' "radios@1 is not live"
check '.absent == []' "a need is absent"
check '.nodes[] | select(.name == "probe") | .status == "running"' "the probe node is not running"
echo "network@1: $(timeout 2 "$bin" graph watch network@1 | head -1 | jq -c '.state | {present, enabled, scanning, current: .current.name, networks: [.networks[].name]}' || true)"
probe() {
    grep -q "$1" "$rt/probe.out" || {
        echo "router-load: FAIL probe: no $1" >&2
        fail=1
    }
}
probe '"type":"result","id":1,"ok":true'
probe '"id":2,"ok":false,"error":"no network nope"'
probe '"id":3,"ok":false,"error":"radios@1 is not in probe'"'"'s needs"'
probe '"scanning":true'
grep -q '"name":"connect".*"args_held":true' "$rt/tap.log" || {
    echo "router-load: FAIL no held connect command went through the tap" >&2
    fail=1
}
if grep -q "$psk" "$rt/tap.log" "$rt/shell.log"; then
    echo "router-load: FAIL the password reached the daemon's socket or a log" >&2
    fail=1
fi
grep -q "a secret was given" "$rt/fake.log" && grep -q "probeqml: connect true" "$rt/shell.log" || {
    echo "router-load: FAIL the password did not reach NetworkManager" >&2
    fail=1
}
log=$(sed 's/\x1b\[[0-9;]*m//g' "$rt/shell.log")
bad=$(grep -E '\.(qml|js)(:[0-9]+(:[0-9]+)?:|\[[0-9]+:)|is not a type|is not installed|Type [^ ]+ unavailable|Failed to load|ReferenceError|TypeError|SyntaxError|router: ' <<<"$log" | grep -v 'fonts\|FontLoader' || true)
if [ -n "$bad" ]; then
    echo "router-load: FAIL QML or router errors:" >&2
    printf '%s\n' "$bad" >&2
    fail=1
fi
if [ "$fail" = 0 ]; then echo "router-load: ok"; else
    echo "--- shell.log" >&2
    grep -iv "GlobalShortcut|global_shortcuts|Socket error|vault:" "$rt/shell.log" | head -60 >&2
fi
exit "$fail"
