import QtQuick
import "../../../core"
import "../../../modules/connect"
import "../../../modules/connect/connect.js" as P
import ".."
import "../blocks"

// The bar's "connect" entry (PB1): one bar slot with the phone's glyph
// (smartphone, mobile_charge while charging, mobile_off dimmed while
// away; peach when low), a yellow dot while a device asks to pair, else a
// primary one for unread messages. Hover
// opens the connect popout, a click or right-click pins it; the launcher's
// phone row pins it too. A new phone asking to pair is the one shown while
// nothing is paired; with nothing paired but devices in reach, the outlined glyph (the
// popout offers Pair). Empty (no layout space) while the connect app is off
// or nothing is paired, asking or in reach.
//   info:    ConnectInfo (default: live)
//   popouts: the bar's BarPopoutState (null: no popout, e.g. the gallery)
Item {
    id: root

    property var info: Connect.info
    property var popouts: null

    readonly property var device: P.shown(info)
    readonly property bool unpaired: device === null && P.strangers(info).length > 0
    readonly property bool empty: info?.enable !== true || (device === null && !unpaired)
    readonly property string dot: ConnectLook.dot(info)

    implicitHeight: Look.barPillWidth

    function centre(): real {
        return root.mapToItem(null, 0, root.height / 2).y;
    }
    function pin(): void {
        if (root.popouts !== null)
            root.popouts.pin("connect", "connect", null, root.centre());
    }

    Accessible.role: Accessible.Button
    Accessible.name: (device?.name ?? "Phone") + (P.charge(device) !== null ? ", " + P.charge(device) + " %" : "")
    Accessible.onPressAction: root.pin()

    Connections {
        target: root.popouts
        function onKeyOpen(kind: string) {
            if (kind === "connect" && !root.empty)
                root.pin();
        }
    }

    HoverHandler {
        onHoveredChanged: {
            if (root.popouts === null)
                return;
            if (hovered)
                root.popouts.hover("connect", "connect", null, root.centre());
            else
                root.popouts.unhover("connect");
        }
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: root.pin()
    }

    Item {
        anchors.centerIn: parent
        width: Look.barPillWidth
        height: Look.barPillWidth

        Icon {
            anchors.centerIn: parent
            name: root.unpaired ? "smartphone" : ConnectLook.glyph(root.device)
            size: Look.barIconSize
            filled: !root.unpaired
            color: root.unpaired ? Theme.onSurfaceVariant : ConnectLook.tone(root.device)
        }

        Rectangle {
            visible: root.dot !== ""
            x: parent.width - width - Look.space.xs / 2
            y: Look.space.xs / 2
            width: Look.sharingDot
            height: Look.sharingDot
            radius: Look.radiusFull
            color: root.dot === "yellow" ? Theme.yellow : Theme.primary
            border.width: Look.stroke.ring
            border.color: Look.surfaceColor(Look.barLevel)
        }
    }
}
