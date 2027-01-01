#!/usr/bin/env bash
# The router with its first nodes (196) in a real shell: inside tools/sandbox
# a headless sway, a fake Hyprland, a private system bus with fake-radios
# (fake NetworkManager, logind and BlueZ) and fake-power (fake UPower and
# power-profiles-daemon), and `spectra shell` with this tree's nodes. Fails
# unless `spectra graph` shows the network, audio and bluetooth nodes running in
# qs and the brightness (a fake keyboard backlight only), power and pairing nodes
# in the daemon, network@1, radios@1, audio@1, power@1, brightness@1,
# bluetooth@1, pairing@1, tray@1 (no items), indicator@1, workspaces@1, views@1
# (the clock's and the workspaces' views) and modes@1 (the modes node, daemon) live and
# commands reach every node (the power actions reach the fake logind only), or on a
# QML error in the log (the bar's status and audio entries and
# the Wi-Fi settings page are on screen; the weather node runs; a layout
# group and an id nothing fills, warned), or if a password a QML node sends
# to network@1 shows up on the daemon's socket.
#   nix develop -c tools/router-test/load.sh [seconds]   (a built spectra,
#   fake-radios and fake-power: SPECTRA_BIN / FAKE_RADIOS / FAKE_POWER, else
#   $CARGO_TARGET_DIR/debug/…)
set -euo pipefail
. "$(dirname "$(readlink -f "$0")")/../lib/sandbox.sh"
sandbox_reexec "$0" "$@"

here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
repo=$(cd "$here/../.." && pwd)
secs=${1:-8}
target=${CARGO_TARGET_DIR:-$repo/target}
bin=${SPECTRA_BIN:-$target/debug/spectra}
fake=${FAKE_RADIOS:-$target/debug/examples/fake-radios}
power=${FAKE_POWER:-$target/debug/examples/fake-power}
for b in "$bin" "$fake" "$power"; do
    [ -x "$b" ] || {
        echo "router-load: missing $b (cargo build; cargo build -p spectra-radios --example fake-radios; -p spectra-power --example fake-power)" >&2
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
"$power" --percent 64 >"$rt/power.log" 2>&1 &
sleep 1

# Brightness on against fakes only: a temp sysfs with a keyboard backlight
# (writes go to fake-radios' logind), and no real ddcutil or brightnessctl.
kbd=$rt/sys/class/leds/tpacpi::kbd_backlight
mkdir -p "$kbd" "$rt/fakebin"
echo 1 >"$kbd/brightness"
echo 2 >"$kbd/max_brightness"
for c in ddcutil brightnessctl; do
    printf '#!/bin/sh\necho "fake %s $*" >&2\nexit 1\n' "$c" >"$rt/fakebin/$c"
    chmod +x "$rt/fakebin/$c"
done
export SPECTRA_SYSFS=$rt/sys PATH=$rt/fakebin:$PATH
sed -i '/^\[brightness\]$/{n;s/enable = false/enable = true/}' "$SPECTRA_CONFIG"

# A probe node (an own process over socat): network@1 commands through the
# router to the QML node and back.
mkdir -p "$rt/nodes/probe"
cat >"$rt/nodes/probe/node.toml" <<TOML
name = "probe"
needs = ["modes@1", "network@1", "audio@1", "indicator@1", "power@1", "brightness@1", "bluetooth@1", "pairing@1", "workspaces@1", "tray@1"]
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
    echo '{"type":"subscribe","node":"probe","contract":"indicator@1"}'
    echo '{"type":"command","node":"probe","contract":"audio@1","id":4,"name":"set_volume","args":{"input":false,"volume":0.5}}'
    echo '{"type":"command","node":"probe","contract":"indicator@1","id":5,"to":"audio","name":"act","args":{"id":"audio","action":"bogus","dir":0,"choice":""}}'
    echo '{"type":"command","node":"probe","contract":"indicator@1","id":6,"to":"audio","name":"act","args":{"id":"audio","action":"mute","dir":0,"choice":""}}'
    echo '{"type":"subscribe","node":"probe","contract":"power@1"}'
    sleep 1
    echo '{"type":"command","node":"probe","contract":"power@1","id":7,"name":"set_profile","args":{"profile":"power-saver"}}'
    echo '{"type":"command","node":"probe","contract":"power@1","id":8,"name":"set_profile","args":{"profile":"turbo"}}'
    echo '{"type":"command","node":"probe","contract":"power@1","id":9,"name":"act","args":{"action":"suspend"}}'
    echo '{"type":"subscribe","node":"probe","contract":"brightness@1"}'
    echo '{"type":"command","node":"probe","contract":"brightness@1","id":10,"name":"step_keyboard","args":{"steps":1}}'
    echo '{"type":"command","node":"probe","contract":"brightness@1","id":11,"name":"key","args":{"focused":null,"steps":1}}'
    echo '{"type":"subscribe","node":"probe","contract":"bluetooth@1"}'
    echo '{"type":"command","node":"probe","contract":"bluetooth@1","id":12,"name":"discover","args":{"on":true}}'
    echo '{"type":"command","node":"probe","contract":"bluetooth@1","id":13,"name":"connect","args":{"device":"/org/bluez/hci0/nope"}}'
    echo '{"type":"command","node":"probe","contract":"pairing@1","id":14,"name":"pair","args":{"device":"/not/bluez"}}'
    echo '{"type":"command","node":"probe","contract":"pairing@1","id":15,"name":"answer","args":{"accept":true,"pin":""}}'
    echo '{"type":"subscribe","node":"probe","contract":"workspaces@1"}'
    echo '{"type":"command","node":"probe","contract":"workspaces@1","id":16,"name":"focus","args":{"monitor":"nope","id":0}}'
    echo '{"type":"command","node":"probe","contract":"workspaces@1","id":17,"name":"scroll","args":{"monitor":"nope","steps":1}}'
    echo '{"type":"command","node":"probe","contract":"workspaces@1","id":18,"name":"toggle_special","args":{"monitor":"nope","name":""}}'
    echo '{"type":"subscribe","node":"probe","contract":"tray@1"}'
    sleep 1
    echo '{"type":"command","node":"probe","contract":"tray@1","id":19,"name":"activate","args":{"item":"nope"}}'
    echo '{"type":"command","node":"probe","contract":"tray@1","id":20,"name":"place","args":{"id":"Signal_status_icon_1","group":"chat"}}'
    echo '{"type":"subscribe","node":"probe","contract":"modes@1"}'
    echo '{"type":"command","node":"probe","contract":"modes@1","id":21,"name":"set","args":{"mode":"locked","setting":"on"}}'
    echo '{"type":"command","node":"probe","contract":"modes@1","id":22,"name":"set","args":{"mode":"gaming","setting":"on"}}'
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
    // The popouts the nodes ship load in this qs (Spectra.Design resolves).
    Component.onCompleted: {
        for (const f of ["audio/AudioPopout.qml", "network/NetworkPopout.qml", "power/PowerPopout.qml", "bluetooth/BluetoothPopout.qml", "tray/TrayBar.qml", "tray/TrayPopout.qml"]) {
            const c = Qt.createComponent("file://$repo/nodes/" + f, Component.PreferSynchronous);
            const o = c.status === Component.Ready ? c.createObject(null, {
                cfg: {}
            }) : null;
            console.warn("probeqml: popout " + f + " " + (o ? "ok" : c.errorString()));
            if (o)
                o.destroy();
        }
    }
}
QML
cat >"$rt/qs" <<SH
#!/bin/sh
SPECTRA_SOCKET=$rt/tap.sock exec $(command -v qs) "\$@"
SH
chmod +x "$rt/qs"
# One log per connection (tap.<pid>.log): the children of one `socat -v`
# would interleave their dumps in a shared log and tear a message.
cat >"$rt/tap-one" <<SH
#!/bin/sh
exec socat -v - UNIX-CONNECT:"$SPECTRA_SOCKET" 2>"$rt/tap.\$\$.log"
SH
chmod +x "$rt/tap-one"
socat UNIX-LISTEN:"$rt/tap.sock",fork EXEC:"$rt/tap-one" &

# The bar's status entry and the Wi-Fi settings page: the consumers of network@1
# (the status pill holds the battery item too).
printf '\n[bar]\nentries = ["workspaces", "spacer", "tray", "status", "audio", "modes"]\n' >>"$SPECTRA_CONFIG"
# Minimal's layout wins over it (198): a group, the clock's view, the
# weather item (off here: no space), the privacy node's views and an id
# nothing fills (warned once).
printf '\n[designs.minimal.layout]\nbar = ["workspaces", "privacy", "sharing", "spacer", "tray", "status", ["wifi", "battery"], "audio", "weather", "nothing-here", "clock", "modes"]\n' >>"$SPECTRA_CONFIG"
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
check '.nodes[] | select(.name == "workspaces") | .status == "running"' "the workspaces node is not running"
check '.contracts[] | select(.id == "workspaces@1") | .live' "workspaces@1 is not live"
check '.contracts[] | select(.id == "radios@1") | .live' "radios@1 is not live"
check '.nodes[] | select(.name == "audio") | .status == "running"' "the audio node is not running"
check '.contracts[] | select(.id == "audio@1") | .live' "audio@1 is not live"
check '.contracts[] | select(.id == "indicator@1") | .live' "indicator@1 is not live"
check '.nodes[] | select(.name == "power") | .status == "running"' "the power node is not running"
check '.contracts[] | select(.id == "power@1") | .live' "power@1 is not live"
check '.nodes[] | select(.name == "brightness") | .status == "running"' "the brightness node is not running"
check '.contracts[] | select(.id == "brightness@1") | .live' "brightness@1 is not live"
check '.nodes[] | select(.name == "bluetooth") | .status == "running"' "the bluetooth node is not running"
check '.nodes[] | select(.name == "pairing") | .status == "running"' "the pairing node is not running"
check '.contracts[] | select(.id == "bluetooth@1") | .live' "bluetooth@1 is not live"
check '.contracts[] | select(.id == "pairing@1") | .live' "pairing@1 is not live"
check '.contracts[] | select(.id == "views@1") | .live' "views@1 is not live"
check '.nodes[] | select(.name == "weather") | .status == "running"' "the weather node is not running"
check '.nodes[] | select(.name == "tray") | .status == "running"' "the tray node is not running"
check '.contracts[] | select(.id == "tray@1") | .live' "tray@1 is not live"
check '.nodes[] | select(.name == "modes") | .status == "running"' "the modes node is not running"
check '.contracts[] | select(.id == "modes@1") | .live' "modes@1 is not live"
check '.nodes[] | select(.name == "privacy") | .status == "running"' "the privacy node is not running"
check '.contracts[] | select(.id == "privacy@1") | .live' "privacy@1 is not live"
check '.absent == []' "a need is absent"
check '.nodes[] | select(.name == "probe") | .status == "running"' "the probe node is not running"
echo "network@1: $(timeout 2 "$bin" graph watch network@1 | head -1 | jq -c '.state | {present, enabled, scanning, current: .current.name, networks: [.networks[].name]}' || true)"
probe() {
    grep -q "$1" "$rt/probe.out" || {
        echo "router-load: FAIL probe: no $1" >&2
        fail=1
    }
}
probe '"id":21,"ok":false,"error":"mode locked cannot be switched"'
probe '"type":"result","id":22,"ok":true'
md=$(timeout 2 "$bin" graph watch modes@1 | head -1 || true)
echo "modes@1: $(jq -c '[.state.modes[] | select(.on)]' <<<"$md" 2>&1 || echo "$md")"
jq -e '.state.modes[] | select(.name == "gaming") | .on and .setting == "on"' >/dev/null <<<"$md" || {
    echo "router-load: FAIL modes@1's set did not reach the engine" >&2
    fail=1
}
probe '"type":"result","id":1,"ok":true'
probe '"id":2,"ok":false,"error":"no network nope"'
probe '"id":3,"ok":false,"error":"radios@1 is not in probe'"'"'s needs"'
probe '"scanning":true'
# audio@1 and indicator@1 reach the audio node (no PipeWire here: no output).
probe '"id":4,"ok":false,"error":"no output"'
probe '"id":5,"ok":false,"error":"no action bogus"'
probe '"type":"result","id":6,"ok":true'
probe '"icon":"no_sound"'
probe '"id":"wifi"'
probe '"percent":64'
probe '"id":7,"ok":true'
probe '"id":8,"ok":false,"error":"no profile \\"turbo\\""'
probe '"id":9,"ok":true'
probe '"icon":"battery_4_bar"'
grep -q "fake-power: profile power-saver" "$rt/power.log" || {
    echo "router-load: FAIL the profile did not reach power-profiles-daemon" >&2
    fail=1
}
grep -q "fake-radios: logind Suspend" "$rt/fake.log" || {
    echo "router-load: FAIL suspend did not reach the (fake) logind" >&2
    fail=1
}
echo "power@1: $(timeout 2 "$bin" graph watch power@1 | head -1 | jq -c '.state | {percent, profile, batteries: [.batteries[].device]}' || true)"
# brightness@1: the keyboard steps through logind, no monitor to control.
probe '"type":"result","id":10,"ok":true'
probe '"id":11,"ok":false,"error":"no controllable monitor"'
grep -q "SetBrightness leds tpacpi::kbd_backlight 2" "$rt/fake.log" || {
    echo "router-load: FAIL the keyboard step did not reach logind" >&2
    fail=1
}
echo "brightness@1: $(timeout 2 "$bin" graph watch brightness@1 | head -1 | jq -c .state || true)"
# bluetooth@1 reaches the QML node (the fake BlueZ), pairing@1 the daemon node.
probe '"type":"result","id":12,"ok":true'
probe '"id":13,"ok":false,"error":"no device /org/bluez/hci0/nope"'
probe '"id":14,"ok":false,"error":"\\"/not/bluez\\" is not a BlueZ device"'
probe '"id":15,"ok":false,"error":"no pairing"'
probe '"id":"bluetooth"'
# tray@1 reaches the QML node; a placement lands in the (temp) state dir.
probe '"id":19,"ok":false,"error":"no tray item nope"'
probe '"id":20,"ok":true'
probe '"placed":\[{"app":"signal","group":"chat"}\]'
probe '"name":"WH-1000 Headphones"'
# workspaces@1 reaches the QML node (the fake Hyprland has no monitors).
probe '"id":16,"ok":false,"error":"not a regular workspace: 0"'
probe '"id":17,"ok":false,"error":"no monitor nope"'
probe '"id":18,"ok":false,"error":"no special workspace open on nope"'
probe '"monitors":\[\],"workspaces":\[\]'
for f in audio/AudioPopout.qml network/NetworkPopout.qml power/PowerPopout.qml bluetooth/BluetoothPopout.qml; do
    grep -q "probeqml: popout $f ok" "$rt/shell.log" || {
        echo "router-load: FAIL the popout $f does not load" >&2
        fail=1
    }
done
vw=$(timeout 2 "$bin" graph watch views@1 | head -1 || true)
echo "views@1: $(jq -c "[.state.views | keys[]]" <<<"$vw" 2>&1 || echo "$vw")"
jq -e '.state.views.clock.fits == ["bar"]' >/dev/null <<<"$vw" || {
    echo "router-load: FAIL views@1 does not list the clock's view" >&2
    fail=1
}
jq -e '.state.views.workspaces.fits == ["bar"]' >/dev/null <<<"$vw" || {
    echo "router-load: FAIL views@1 does not list the workspaces view" >&2
    fail=1
}
echo "indicator@1: $(timeout 2 "$bin" graph watch indicator@1 | head -1 | jq -c '[.state[].items[] | {id, icon, tone}]' || true)"
grep -q '"name":"connect".*"args_held":true' "$rt"/tap.*.log || {
    echo "router-load: FAIL no held connect command went through the tap" >&2
    fail=1
}
if grep -q "$psk" "$rt"/tap.*.log "$rt/shell.log"; then
    echo "router-load: FAIL the password reached the daemon's socket or a log" >&2
    fail=1
fi
grep -q "a secret was given" "$rt/fake.log" && grep -q "probeqml: connect true" "$rt/shell.log" || {
    echo "router-load: FAIL the password did not reach NetworkManager" >&2
    fail=1
}
log=$(sed 's/\x1b\[[0-9;]*m//g' "$rt/shell.log")
grep -q 'bar: nothing fills the entry "nothing-here"' <<<"$log" || {
    echo "router-load: FAIL no warning for the bar entry nothing fills" >&2
    fail=1
}
grep -q "designs.minimal.layout.bar replaces bar.entries" <<<"$log" || {
    echo "router-load: FAIL no config warning for the layout over bar.entries" >&2
    fail=1
}
bad=$(grep -E '\.(qml|js)(:[0-9]+(:[0-9]+)?:|\[[0-9]+:)|is not a type|is not installed|Type [^ ]+ unavailable|Failed to load|ReferenceError|TypeError|SyntaxError|router: ' <<<"$log" | grep -v 'fonts\|FontLoader\|nothing fills the entry "nothing-here"' || true)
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
