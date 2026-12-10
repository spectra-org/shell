pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../core"
import "../../../modules/launcher"
import "../../../modules/connect"
import "../../../modules/connect/connect.js" as P
import ".."
import "../blocks"

// The connect popout (PP1), inside the bar's popout: a pairing request on
// top until answered, the phone (ConnectHeader), its mobile network, five
// round actions (Ping, Find, Send file, Messages, Run), then the phone's
// own commands as menu rows (five at most; the rest in the launcher).
// Away: everything that needs the phone fades out. A device asking to pair
// is the one shown while it asks; with nothing paired, the devices in reach
// with Pair (ConnectPairRow).
//   info:    ConnectInfo (default: live)
//   controller: the bar's BarPopoutState (closed after an action that opens
//            something else; null in the gallery)
//   now:     the time "last seen" counts from (default: the clock)
ColumnLayout {
    id: root

    property var info: Connect.info
    property var controller: null
    property real now: clock.now

    readonly property var device: P.shown(info)
    readonly property var strangers: device === null ? P.strangers(info) : []
    readonly property bool paired: device?.paired === true
    readonly property var asking: (info?.devices ?? []).find(d => P.asking(d)) ?? null
    readonly property bool on: device?.reachable === true && paired
    readonly property var can: device?.can ?? ({})
    readonly property var commands: device?.commands ?? []
    readonly property int maxCommands: 5

    property real naturalWidth: Look.barPopoutMaxWidth
    spacing: Look.space.md

    QtObject {
        id: clock
        property real now: Date.now()
        readonly property Timer tick: Timer {
            interval: 60000
            running: true
            repeat: true
            onTriggered: clock.now = Date.now()
        }
    }

    function act(op: string, arg: string): void {
        Connect.act(op, root.device?.id ?? "", arg);
    }
    function away(): void {
        root.controller?.close();
    }

    ConnectPairAsk {
        visible: root.asking !== null
        Layout.fillWidth: true
        device: root.asking
        onAnswered: accept => Connect.act(accept ? "accept" : "reject", root.asking?.id ?? "", "")
    }

    ConnectHeader {
        visible: root.device !== null
        Layout.fillWidth: true
        device: root.device
        now: root.now
    }

    Label {
        visible: root.device === null && root.asking === null
        Layout.fillWidth: true
        color: Theme.onSurfaceVariant
        wrapMode: Text.Wrap
        text: root.strangers.length > 0 ? "No phone paired. Pair one in reach, or in the KDE Connect app on the phone." : "No phone paired. Pair it in the KDE Connect app on the phone."
    }

    Repeater {
        model: root.strangers

        ConnectPairRow {
            required property var modelData
            Layout.fillWidth: true
            device: modelData
            onAct: op => Connect.act(op, modelData.id, "")
        }
    }

    RowLayout {
        visible: root.on && P.network(root.device) !== ""
        Layout.fillWidth: true
        spacing: Look.space.md

        Icon {
            name: "signal_cellular_alt"
            size: Look.icon.md
            filled: true
            color: Theme.onSurfaceVariant
        }
        Label {
            Layout.fillWidth: true
            color: Theme.onSurfaceVariant
            text: "Mobile network"
        }
        Label {
            role: "bodyStrong"
            tabular: true
            text: P.network(root.device)
        }
    }

    Divider {
        visible: root.paired
    }

    RowLayout {
        visible: root.paired
        Layout.fillWidth: true
        spacing: 0

        ConnectAction {
            Layout.fillWidth: true
            icon: "notifications_active"
            text: "Ping"
            on: root.on && root.can.ping === true
            onClicked: root.act("ping", "")
        }
        ConnectAction {
            Layout.fillWidth: true
            icon: "ring_volume"
            text: "Find"
            on: root.on && root.can.ring === true
            onClicked: root.act("ring", "")
        }
        ConnectAction {
            Layout.fillWidth: true
            icon: "upload_file"
            text: "Send file"
            on: root.on && root.can.share === true
            onClicked: {
                Connect.sendFile();
                root.away();
            }
        }
        ConnectAction {
            Layout.fillWidth: true
            icon: "sms"
            text: "Messages"
            on: root.device?.paired === true
            onClicked: {
                root.act("messages", "");
                root.away();
            }
        }
        ConnectAction {
            Layout.fillWidth: true
            icon: "terminal"
            text: "Run"
            on: root.on && root.can.commands === true && root.commands.length > 0
            onClicked: {
                root.away();
                Launcher.show();
                Launcher.query = Launcher.prefix + "run";
            }
        }
    }

    Divider {
        visible: root.paired && root.commands.length > 0
    }

    Label {
        visible: root.paired && root.commands.length > 0
        role: "label"
        color: Theme.onSurfaceVariant
        text: "Commands"
    }

    ColumnLayout {
        visible: root.paired && root.commands.length > 0
        Layout.fillWidth: true
        Layout.leftMargin: -Look.space.md
        Layout.rightMargin: -Look.space.md
        spacing: 0

        Repeater {
            model: root.commands.slice(0, root.maxCommands)

            ConnectMenuRow {
                required property var modelData
                Layout.fillWidth: true
                icon: "terminal"
                text: modelData.name
                on: root.on && root.can.commands === true
                onClicked: root.act("run", modelData.key)
            }
        }
        Label {
            visible: root.commands.length > root.maxCommands
            Layout.leftMargin: Look.space.md
            role: "bodySmall"
            color: Theme.onSurfaceVariant
            text: "+ " + (root.commands.length - root.maxCommands) + " more in the launcher"
        }
    }

    component Divider: Rectangle {
        Layout.fillWidth: true
        implicitHeight: Look.stroke.hairline
        color: Theme.outlineVariant
    }
}
