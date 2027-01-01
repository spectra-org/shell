# shellcheck shell=bash
# A QML node in the same qs as the network node joins a secured network: its
# password must reach NetworkManager and never the daemon's socket. qs talks
# to the daemon through a tap that records every byte. The same node loads
# the popouts the other nodes ship.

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

check_qml() {
    local f
    for f in audio/AudioPopout.qml network/NetworkPopout.qml power/PowerPopout.qml bluetooth/BluetoothPopout.qml; do
        grep -q "probeqml: popout $f ok" "$rt/shell.log" || flunk "the popout $f does not load"
    done
    grep -q '"name":"connect".*"args_held":true' "$rt"/tap.*.log || flunk "no held connect command went through the tap"
    if grep -q "$psk" "$rt"/tap.*.log "$rt/shell.log"; then
        flunk "the password reached the daemon's socket or a log"
    fi
    grep -q "a secret was given" "$rt/fake.log" && grep -q "probeqml: connect true" "$rt/shell.log" ||
        flunk "the password did not reach NetworkManager"
}
