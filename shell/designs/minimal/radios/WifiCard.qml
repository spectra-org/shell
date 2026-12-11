pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import ".."
import "../../../core"
import "../../../modules/bluetooth"
import "../../../modules/network"
import "../../../modules/radios"
import "../blocks"
import "glyphs.js" as G

// The Wi-Fi popout (166 NW3, 177 RA2), inside BarPopout: the airplane block, the
// Wi-Fi switch, the current network (connected, connecting with a sweep,
// limited with the sign-in button, wired, or none), then the networks:
// saved in range first, then by signal; a click opens a row (NetItem).
// NetworkManager scans while it is open. Opening a password card pins
// the popout, so it takes the keyboard.
//   net:      the Wi-Fi state (default: live, Wifi.view)
//   airplane, airplaneAvailable, btOn: shown instead of the live ones (gallery)
//   cfg:      the bar's [bar.status] (portal_url)
//   popouts:  the bar's BarPopoutState (null: the gallery)
//   opened, typed, reveal: a row opened with typed text (gallery)
ColumnLayout {
    id: root

    property var net: Wifi.view
    property bool airplane: Radios.airplane
    property bool airplaneAvailable: Radios.available
    property bool btOn: Bt.view.enabled
    property var cfg: null
    property var popouts: null
    property string opened: ""
    property string typed: ""
    property bool reveal: false

    readonly property real naturalWidth: Look.barPopoutMaxWidth - 2 * Look.padding
    readonly property var cur: net.current
    readonly property bool limited: cur !== null && !cur.connecting && (net.connectivity === "limited" || net.connectivity === "portal")
    readonly property int maxRows: 8

    spacing: Look.space.xs

    Component.onCompleted: if (popouts !== null)
        Wifi.scan(true)
    Component.onDestruction: if (popouts !== null)
        Wifi.scan(false)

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
        onToggled: Wifi.setEnabled(!root.net.enabled)
    }

    EmptyNote {
        visible: !root.net.enabled
        Layout.fillWidth: true
        icon: "signal_wifi_off"
        text: root.airplane ? "Off by airplane mode. Turn it on here for the plane's network; airplane mode stays on." : "Wi-Fi is off"
    }

    // The current network (or wired, or none).
    Rectangle {
        visible: root.net.enabled
        Layout.fillWidth: true
        implicitHeight: current.implicitHeight + 2 * Look.space.sm
        radius: Look.radiusSmall
        color: Theme.surfaceContainerHigh

        ColumnLayout {
            id: current
            x: Look.space.sm
            y: Look.space.sm
            width: parent.width - 2 * Look.space.sm
            spacing: Look.space.sm

            RowLayout {
                Layout.fillWidth: true
                spacing: Look.space.md

                Icon {
                    id: curIcon
                    name: root.cur ? (root.cur.connecting ? G.BARS[3] : G.wifiBars(root.cur.signal)) : root.net.wired ? "lan" : G.BARS[0]
                    size: Look.icon.md
                    filled: true
                    color: root.cur ? (root.limited ? Theme.yellow : Theme.primary) : root.net.wired ? Theme.primary : Theme.outline

                    SequentialAnimation on opacity {
                        running: root.cur?.connecting ?? false
                        loops: Animation.Infinite
                        onRunningChanged: if (!running)
                            curIcon.opacity = 1
                        NumberAnimation {
                            to: 0.35
                            duration: 600
                        }
                        NumberAnimation {
                            to: 1
                            duration: 600
                        }
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Label {
                        Layout.fillWidth: true
                        role: "bodyStrong"
                        elide: Text.ElideRight
                        color: root.cur || root.net.wired ? Theme.onSurface : Theme.onSurfaceVariant
                        text: root.cur ? root.cur.name : root.net.wired ? "Wired" : "Not connected"
                    }
                    Label {
                        Layout.fillWidth: true
                        role: "caption"
                        elide: Text.ElideRight
                        color: root.limited ? Theme.yellow : Theme.onSurfaceVariant
                        text: {
                            if (root.cur)
                                return root.cur.connecting ? "Connecting…" : root.limited ? "Limited · the network wants a sign-in" : "Connected · " + Math.round(root.cur.signal * 100) + " %";
                            if (root.net.wired) {
                                const s = root.net.wired.speed;
                                return "Connected" + (s > 0 ? " · " + (s >= 1000 ? s / 1000 + " Gb/s" : s + " Mb/s") : "") + " · Wi-Fi stays on as fallback";
                            }
                            return "Pick a network below";
                        }
                    }
                }
                IconButton {
                    visible: root.cur !== null
                    kind: "tonal"
                    size: "sm"
                    icon: root.cur?.connecting ? "close" : "link_off"
                    accessibleName: root.cur?.connecting ? "Cancel" : "Disconnect"
                    onClicked: Wifi.disconnect(root.cur.name)
                }
            }
            Sweep {
                visible: root.cur?.connecting ?? false
                Layout.fillWidth: true
            }
            Button {
                visible: root.limited
                Layout.fillWidth: true
                kind: "tonal"
                size: "sm"
                icon: "open_in_new"
                text: "Open the sign-in page"
                onClicked: Wifi.openPortal(root.cfg?.portal_url ?? "http://neverssl.com")
            }
        }
    }

    SectionLabel {
        visible: root.net.enabled
        Layout.fillWidth: true
        text: "Networks"
        busyText: "Scanning…"
        glyph: "refresh"
        busy: root.net.scanning
        onClicked: Wifi.scan(true)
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
        model: root.net.enabled ? root.net.networks : []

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
                    Wifi.connect(modelData.name, "");
                    return;
                }
                root.opened = modelData.name;
                if (asks && root.popouts !== null) {
                    root.popouts.pin("wifi", "wifi", null, root.popouts.anchorY);
                    Qt.callLater(focusField);
                }
            }
            onConnect: psk => {
                Wifi.connect(modelData.name, psk);
                if (!asks)
                    root.opened = "";
            }
            onForget: {
                Wifi.forget(modelData.name);
                root.opened = "";
            }
            onCancel: root.opened = ""
        }
    }
}
