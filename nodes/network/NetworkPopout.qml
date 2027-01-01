pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Spectra.Contracts
import Spectra.Design
import Spectra.Design.Minimal

// The Wi-Fi popout the network node ships (166 NW3, 177 RA2); the bar's
// popout host loads it: the airplane block, the
// Wi-Fi switch, the current network (connected, connecting with a sweep,
// limited with the sign-in button, wired, or none), then the networks:
// saved in range first, then by signal; a click opens a row (NetItem).
// NetworkManager scans while it is open. Opening a password card pins
// the popout, so it takes the keyboard. A foot row opens Settings › Wi-Fi.
//   net:      the Wi-Fi state (default: network@1's state)
//   airplane, airplaneAvailable, btOn: shown instead of radios@1's (gallery;
//             btOn: Bluetooth present and not blocked)
//   cfg:      the bar's [bar.status] (portal_url)
//   popouts:  the bar's BarPopoutState (null: the gallery)
//   opened, typed, reveal: a row opened with typed text (gallery)
ColumnLayout {
    id: root

    property var net: network.state
    property bool airplane: radios.state.airplane ?? false
    property bool airplaneAvailable: radios.state.rfkill ?? false
    property bool btOn: (radios.state.bluetooth?.present ?? false) && !(radios.state.bluetooth?.soft ?? false)
    property var cfg: null
    property var popouts: null
    property string opened: ""
    property string typed: ""
    property bool reveal: false

    readonly property real naturalWidth: Look.barPopoutMaxWidth - 2 * Look.padding
    readonly property int maxRows: 8

    spacing: Look.space.xs

    Network {
        id: network
    }
    Radios {
        id: radios
    }

    Component.onCompleted: if (popouts !== null)
        network.scan(true)
    Component.onDestruction: if (popouts !== null)
        network.scan(false)

    // The content outlives a closed popout: the opened row does not.
    Connections {
        target: root.popouts
        function onShownChanged() {
            if (!root.popouts.shown)
                root.opened = "";
        }
    }

    // A failed password brings its card back.
    onNetChanged: {
        if (net.failed?.wrongPassword && opened !== net.failed.name)
            opened = net.failed.name;
    }

    AirplaneRow {
        Layout.fillWidth: true
        available: root.airplaneAvailable
        on: root.airplane
        wifiOn: root.net.enabled
        btOn: root.btOn
    }

    RadioHeader {
        Layout.fillWidth: true
        title: "Wi-Fi"
        checked: root.net.enabled
        onToggled: network.setEnabled(!root.net.enabled)
    }

    EmptyNote {
        visible: !root.net.enabled
        Layout.fillWidth: true
        icon: "signal_wifi_off"
        text: root.airplane ? "Off by airplane mode. Turn it on here for the plane's network; airplane mode stays on." : "Wi-Fi is off"
    }

    WifiCurrent {
        visible: root.net.enabled
        Layout.fillWidth: true
        net: root.net
        cfg: root.cfg
    }

    SectionLabel {
        visible: root.net.enabled
        Layout.fillWidth: true
        text: "Networks"
        busyText: "Scanning…"
        glyph: "refresh"
        busy: root.net.scanning
        onClicked: network.scan(true)
    }
    Sweep {
        visible: root.net.enabled && root.net.scanning
        Layout.fillWidth: true
        Layout.leftMargin: Look.space.xs
        Layout.rightMargin: Look.space.xs
    }

    StyledListView {
        id: list
        visible: root.net.enabled
        Layout.fillWidth: true
        // Eight rows, then it scrolls; an opened card adds its own height.
        implicitHeight: Math.min(contentHeight, root.maxRows * (Look.control.sm + spacing) + (root.opened !== "" ? 3 * Look.control.sm + Look.control.lg : 0))
        interactive: contentHeight > height
        clip: true
        spacing: Look.space.xs
        model: NetModel {
            networks: root.net.enabled ? root.net.networks : []
            held: root.opened !== ""
        }

        delegate: NetItem {
            required property var modelData
            width: list.width
            entry: modelData
            open: root.opened === modelData.name
            wrong: (root.net.failed?.name ?? "") === modelData.name && (root.net.failed?.wrongPassword ?? false)
            typed: open ? root.typed : ""
            reveal: open && root.reveal
            onPicked: {
                if (!modelData.secure && !modelData.known) {
                    network.connect(modelData.name, "");
                    return;
                }
                root.opened = modelData.name;
                if (asks && root.popouts !== null) {
                    root.popouts.keep();
                    Qt.callLater(focusField);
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

    SettingsLink {
        Layout.fillWidth: true
        page: "wifi"
        text: "Wi-Fi settings…"
        popouts: root.popouts
    }
}
