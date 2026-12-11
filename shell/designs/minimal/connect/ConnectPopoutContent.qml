pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../core"
import "../../../modules/connect"
import "../../../modules/connect/connect.js" as P
import ".."
import "../blocks"
import "../sharepicker"

// The connect menu (CM2, 175), inside the bar's popout: a card per device
// asking to pair (its key, Accept/Reject); the paired devices as rows in
// the `[connect] devices` order (in reach first, away ones dimmed at the
// end, `[connect.menu] away`), at most `max_rows` ("n more in Connect");
// one action strip for the selected row; Open Connect and Pair a new
// device… at the bottom. With nothing paired, the devices in reach with
// Pair. Pinned it takes the keyboard: ↑/↓ or j/k move, Enter opens the window on
// the row, p f s m r act on it, o opens Connect, n pairs (Esc: the popout).
// It opens on P.openOn; a click, a key or an accessibility press selects
// (a click on the selected row opens the window on it), hover only lights.
//   info:       ConnectInfo (default: live)
//   controller: the bar's BarPopoutState (closed after an action that
//               opens something else; null in the gallery)
//   pinned:     it has the keyboard (shows the key hints)
//   selected:   a fixed row for the strip (the gallery; -1: P.openOn)
//   now:        the time "last seen" counts from (default: the clock)
ColumnLayout {
    id: root

    property var info: Connect.info
    property var controller: null
    property bool pinned: false
    property int selected: -1
    // The row chosen since this opening (an id; "" none yet).
    property string picked: ""
    property real now: clock.now

    readonly property var menu: P.menuRows(info)
    readonly property var rows: menu.rows
    readonly property var askers: P.askers(info)
    readonly property var strangers: P.strangers(info)
    readonly property int current: {
        if (selected >= 0)
            return Math.min(selected, rows.length - 1);
        const i = picked !== "" ? rows.findIndex(d => d.id === picked) : -1;
        return i >= 0 ? i : P.openOn(rows, Connect.chosen);
    }
    readonly property var device: rows[Math.max(0, current)] ?? null
    readonly property var actions: P.actions(device)
    readonly property int reach: P.inReach(info).length

    property real naturalWidth: Look.barPopoutMaxWidth
    spacing: Look.space.md

    onPinnedChanged: {
        if (pinned)
            forceActiveFocus();
    }
    Component.onCompleted: {
        if (pinned)
            forceActiveFocus();
    }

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

    // Each opening starts again from P.openOn.
    Connections {
        target: root.controller
        function onSerialChanged(): void {
            root.picked = "";
        }
    }

    // Row `i` gets the strip, and the menu opens on it next time unless a
    // configured device is in reach.
    function choose(i: int): void {
        const d = root.rows[i];
        if (!d)
            return;
        root.selected = -1;
        root.picked = d.id;
        Connect.chosen = d.id;
    }

    function away(): void {
        root.controller?.close();
    }
    function window(device: string, page: string): void {
        Connect.open(device, page);
        root.away();
    }
    // An action of the strip on the selected device.
    function act(op: string): void {
        const a = root.actions.find(x => x.op === op);
        const id = root.device?.id ?? "";
        if (!a || !a.on || id === "")
            return;
        switch (op) {
        case "send":
            Connect.sendFile(id);
            root.away();
            break;
        case "messages":
            Connect.act("messages", id, "");
            root.away();
            break;
        case "run":
            root.window(id, "commands");
            break;
        default:
            Connect.act(op, id, "");
        }
    }

    Keys.onPressed: e => root.press(e)

    // A key while pinned: ↑/↓ or j/k move the selection, Enter opens the
    // window on it, the letters act; `e.accepted` when it was ours.
    function press(e: var): void {
        if (!root.pinned)
            return;
        const n = root.rows.length;
        const down = e.key === Qt.Key_Down || e.text === "j";
        if (down || e.key === Qt.Key_Up || e.text === "k") {
            if (n > 0)
                root.choose((Math.max(0, root.current) + (down ? 1 : n - 1)) % n);
        } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
            root.window(root.device?.id ?? "", "");
        } else if (e.text === "o") {
            root.window("", "");
        } else if (e.text === "n") {
            root.window("", "");
        } else {
            const a = root.actions.find(x => x.key === e.text);
            if (!a)
                return;
            root.act(a.op);
        }
        e.accepted = true;
    }

    Repeater {
        model: root.askers

        ConnectPairAsk {
            required property var modelData
            Layout.fillWidth: true
            device: modelData
            onAnswered: accept => Connect.act(accept ? "accept" : "reject", modelData.id, "")
        }
    }

    RowLayout {
        visible: root.rows.length > 0
        Layout.fillWidth: true
        spacing: Look.space.md

        Label {
            Layout.fillWidth: true
            role: "title"
            text: "Devices"
        }
        Label {
            role: "bodySmall"
            color: Theme.onSurfaceVariant
            text: root.reach > 0 ? root.reach + " in reach" : "none in reach"
        }
    }

    ColumnLayout {
        visible: root.rows.length > 0
        Layout.fillWidth: true
        Layout.leftMargin: -Look.space.sm
        Layout.rightMargin: -Look.space.sm
        spacing: 0

        Repeater {
            model: root.rows

            ConnectDeviceRow {
                required property var modelData
                required property int index
                Layout.fillWidth: true
                device: modelData
                chosen: index === root.current
                now: root.now
                onClicked: {
                    if (index === root.current)
                        root.window(modelData.id, "");
                    else
                        root.choose(index);
                }
            }
        }
        ConnectMenuRow {
            visible: root.menu.more > 0
            Layout.fillWidth: true
            icon: "more_horiz"
            text: root.menu.more + " more in Connect"
            onClicked: root.window("", "")
        }
    }

    Label {
        visible: root.rows.length === 0 && root.askers.length === 0
        Layout.fillWidth: true
        color: Theme.onSurfaceVariant
        wrapMode: Text.Wrap
        text: root.strangers.length > 0 ? "Nothing paired yet. Pair a device in reach:" : P.listed(root.info).length > 0 ? "No device in reach." : "Nothing paired yet. Open KDE Connect on the other device, then pair it here."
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

    // The selected row's actions.
    Rectangle {
        visible: root.device !== null && root.actions.length > 0
        Layout.fillWidth: true
        implicitHeight: strip.implicitHeight + 2 * Look.space.sm
        radius: Look.radiusNormal
        color: Theme.surfaceContainerHigh

        ColumnLayout {
            id: strip
            anchors.fill: parent
            anchors.margins: Look.space.sm
            spacing: Look.space.sm

            Label {
                Layout.leftMargin: Look.space.sm
                role: "label"
                color: Theme.onSurfaceVariant
                elide: Text.ElideRight
                Layout.fillWidth: true
                text: root.device?.name ?? ""
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 0

                Repeater {
                    model: root.actions

                    ConnectAction {
                        required property var modelData
                        Layout.fillWidth: true
                        icon: modelData.icon
                        text: modelData.text
                        on: modelData.on
                        onClicked: root.act(modelData.op)
                    }
                }
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.leftMargin: -Look.space.md
        Layout.rightMargin: -Look.space.md
        spacing: 0

        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: Look.space.md
            Layout.rightMargin: Look.space.md
            Layout.bottomMargin: Look.space.xs
            implicitHeight: Look.stroke.hairline
            color: Theme.outlineVariant
        }
        ConnectMenuRow {
            Layout.fillWidth: true
            icon: "open_in_new"
            text: "Open Connect"
            hint: root.pinned ? "o" : ""
            onClicked: root.window("", "")
        }
        ConnectMenuRow {
            Layout.fillWidth: true
            icon: "add_link"
            text: "Pair a new device…"
            hint: root.pinned ? "n" : ""
            onClicked: root.window("", "")
        }
    }

    Flow {
        visible: root.pinned
        Layout.fillWidth: true
        spacing: Look.space.md

        KeyHint {
            key: "↑ ↓ j k"
            text: "move"
        }
        KeyHint {
            key: "↵"
            text: "window"
        }
        KeyHint {
            key: "p f s m r"
            text: "act"
        }
        KeyHint {
            key: "Esc"
            text: "close"
        }
    }
}
