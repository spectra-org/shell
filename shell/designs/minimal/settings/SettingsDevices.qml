pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../core"
import "../../../modules/phone"
import "../../../modules/phone/connect.js" as P
import ".."
import "../blocks"
import "../phone"
import "../radios"

// Settings › Devices (178): Connect's pairing, from state.connect through
// the daemon like the bar's menu: a card per pairing request (the key
// both sides show), the paired devices (Open in Connect, Unpair with a
// confirm), the ones in reach to pair (Refresh looks again). Without the
// connect app (off in config, or kdeconnectd not answering) a short note.
// Everything else about a device is in Connect's window (the main button).
//   info: state.connect (the gallery's own); confirming: the device id
//   whose Unpair asks (page state)
//   the frame's: hasMain, mainText, mainIcon, mainEnabled, main()
Item {
    id: root

    property var info: Connect.info
    property string confirming: ""
    property real now: Date.now()

    readonly property bool running: info.enable === true && info.available === true
    readonly property var paired: (info.devices ?? []).filter(d => d.paired)
    readonly property var askers: P.askers(info)
    readonly property var strangers: (info.devices ?? []).filter(d => !d.paired && d.reachable && !P.asking(d))
    readonly property bool fill: !running

    readonly property bool hasMain: info.enable === true
    readonly property string mainText: "Open Connect"
    readonly property string mainIcon: "open_in_new"
    readonly property bool mainEnabled: true
    function main(): void {
        Connect.open("", "");
    }

    implicitHeight: running ? column.implicitHeight : 0

    SettingsNotice {
        visible: !root.running
        anchors.fill: parent
        icon: "devices_off"
        title: "Connect isn't running"
        text: root.info.enable !== true ? "Pairing phones and tablets needs the connect app: [connect] enable in your config." : "Spectra starts it with the shell; it waits for kdeconnectd (KDE Connect) on the session bus."
    }

    ColumnLayout {
        id: column
        visible: root.running
        width: parent.width
        spacing: Look.space.xs

        Repeater {
            model: root.askers

            ConnectPairAsk {
                required property var modelData
                Layout.fillWidth: true
                Layout.bottomMargin: Look.space.sm
                device: modelData
                onAnswered: yes => Connect.act(yes ? "accept" : "reject", modelData.id, "")
            }
        }

        SectionLabel {
            visible: root.paired.length > 0
            Layout.fillWidth: true
            text: "Paired"
        }
        Repeater {
            model: root.paired

            RowLayout {
                id: row
                required property var modelData
                readonly property bool asking: root.confirming === modelData.id
                Layout.fillWidth: true
                spacing: Look.space.sm

                ConnectDeviceRow {
                    Layout.fillWidth: true
                    device: row.modelData
                    now: root.now
                    onClicked: Connect.open(row.modelData.id, "")
                }
                Button {
                    visible: !row.asking
                    size: "sm"
                    kind: "tonal"
                    icon: "open_in_new"
                    text: "Open in Connect"
                    onClicked: Connect.open(row.modelData.id, "")
                }
                Button {
                    size: "sm"
                    kind: row.asking ? "filled" : "tonal"
                    text: row.asking ? "Unpair" : "Unpair…"
                    onClicked: {
                        if (row.asking) {
                            Connect.act("unpair", row.modelData.id, "");
                            root.confirming = "";
                        } else
                            root.confirming = row.modelData.id;
                    }
                }
                Button {
                    visible: row.asking
                    size: "sm"
                    kind: "tonal"
                    text: "Cancel"
                    onClicked: root.confirming = ""
                }
            }
        }

        SectionLabel {
            Layout.fillWidth: true
            Layout.topMargin: root.paired.length > 0 ? Look.space.md : 0
            text: "In reach, not paired"
            glyph: "refresh"
            onClicked: Connect.act("refresh", "", "")
        }
        Repeater {
            model: root.strangers

            ConnectPairRow {
                required property var modelData
                Layout.fillWidth: true
                Layout.leftMargin: Look.space.sm
                Layout.rightMargin: Look.space.md
                device: modelData
                onAct: op => Connect.act(op, modelData.id, "")
            }
        }
        Label {
            visible: root.strangers.length === 0
            Layout.fillWidth: true
            Layout.leftMargin: Look.space.xs
            role: "caption"
            color: Theme.onSurfaceVariant
            wrapMode: Text.Wrap
            text: "Nothing new in reach. Open KDE Connect on the other device, on the same network."
        }
        SettingsConfigRows {
            Layout.fillWidth: true
            Layout.topMargin: Look.space.md
            page: "devices"
        }
    }

    // "last seen" moves on while the page shows.
    Timer {
        running: root.visible && root.running
        interval: 30000
        repeat: true
        onTriggered: root.now = Date.now()
    }
}
