pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../core"
import "../../../contracts" as Contracts
import ".."
import "../blocks"
import "../radios"

// Wi-Fi as a page of a PanelFrame (173 the welcome, 178 the settings
// window), on network@1 with the popout's pieces: the current network,
// the networks nearby (NetworkManager scans while `active`). An open or
// saved network connects on a click; a new secured one opens its row with
// the password field and a line that keeps its place (the note, or "Wrong
// password"). The password goes from the field straight to NetworkManager.
// The frame's main button is this page's while a row asks (Connect),
// while connecting and while Wi-Fi is off; otherwise the host's.
//   net: the Wi-Fi state (default: network@1's state)
//   active: shown (scans); full: the settings page (a saved network opens
//   to Forget and Connect); opened, typed, reveal: an opened row (gallery)
//   hideNames: network names hidden (Settings while sharing; the rows
//   still connect, forget and ask for a password)
//   hasMain, mainText, mainIcon, mainEnabled, main(); back(): bool
ColumnLayout {
    id: root

    property var net: network.state
    property bool active: true
    property bool full: false
    property string opened: ""
    property string typed: ""
    property bool reveal: false
    property bool hideNames: false

    readonly property var cur: net.current
    readonly property bool connecting: cur?.connecting ?? false
    readonly property var openedEntry: (net.networks ?? []).find(n => n.name === opened) ?? null
    readonly property bool asks: openedEntry !== null && openedEntry.secure && !openedEntry.known

    readonly property bool hasMain: !net.enabled || connecting || asks
    readonly property string mainText: !net.enabled ? "Turn on Wi-Fi" : connecting ? "Connecting…" : "Connect"
    readonly property string mainIcon: connecting ? "" : "wifi"
    readonly property bool mainEnabled: !connecting
    function main(): void {
        if (!net.enabled)
            network.setEnabled(true);
        else if (asks)
            rowOf(opened)?.submit();
    }
    // Back closes an opened row first.
    function back(): bool {
        if (opened === "")
            return false;
        opened = "";
        return true;
    }
    function rowOf(name: string): var {
        for (let i = 0; i < rows.count; i++)
            if (rows.itemAt(i)?.entry.name === name)
                return rows.itemAt(i);
        return null;
    }

    spacing: Look.space.sm

    Contracts.Network {
        id: network
    }

    // Only what this page turned on is turned off again.
    property bool scanning: false
    function scan(on: bool): void {
        if (on !== scanning) {
            scanning = on;
            network.scan(on);
        }
    }
    onActiveChanged: scan(active)
    Component.onCompleted: scan(active)
    Component.onDestruction: scan(false)

    // A failed password brings its row back; the one now connecting closes.
    onNetChanged: {
        if (net.failed?.wrongPassword && opened !== net.failed.name)
            opened = net.failed.name;
        else if (cur !== null && cur.name === opened)
            opened = "";
    }

    EmptyNote {
        visible: !root.net.enabled
        Layout.fillWidth: true
        icon: "signal_wifi_off"
        iconColor: Theme.outline
        text: "Wi-Fi is off"
    }
    WifiCurrent {
        visible: root.net.enabled && (root.cur !== null || root.net.wired !== null)
        Layout.fillWidth: true
        net: root.net
        hideNames: root.hideNames
    }
    SectionLabel {
        visible: root.net.enabled
        Layout.fillWidth: true
        text: root.cur !== null || root.net.wired !== null ? "Other networks" : "Networks nearby"
        busyText: "Scanning…"
        glyph: "refresh"
        busy: root.net.scanning
        onClicked: network.scan(true)
    }
    Sweep {
        visible: root.net.enabled && root.net.scanning
        Layout.fillWidth: true
    }

    Repeater {
        id: rows
        model: NetModel {
            networks: root.net.enabled ? root.net.networks : []
            held: root.opened !== ""
        }

        NetItem {
            required property var modelData
            Layout.fillWidth: true
            entry: modelData
            hideNames: root.hideNames
            // Settings: a saved row opens to Forget and Connect.
            buttons: root.full && modelData.known
            note: "Goes straight to NetworkManager; Spectra keeps none of it."
            open: root.opened === modelData.name && (root.asks || root.full && modelData.known)
            wrong: (root.net.failed?.name ?? "") === modelData.name && (root.net.failed?.wrongPassword ?? false)
            typed: open ? root.typed : ""
            reveal: open && root.reveal
            onPicked: {
                if (asks) {
                    root.opened = modelData.name;
                    Qt.callLater(focusField);
                } else if (root.full && modelData.known) {
                    root.opened = root.opened === modelData.name ? "" : modelData.name;
                } else {
                    root.opened = "";
                    network.connect(modelData.name, "");
                }
            }
            onConnect: psk => {
                network.connect(modelData.name, psk);
                if (!asks)
                    root.opened = "";
            }
            onForget: {
                network.forget(modelData.name);
                root.opened = "";
            }
            onCancel: root.opened = ""
        }
    }
}
