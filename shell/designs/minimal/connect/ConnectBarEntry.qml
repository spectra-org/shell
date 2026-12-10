import QtQuick
import "../../../core"
import "../../../modules/connect"
import "../../../modules/connect/connect.js" as P
import ".."
import "../blocks"

// The bar's one "connect" entry (175). CE2 (`[connect.bar] look =
// "devices"`): the devices glyph with the count in reach under it ("–" for
// none). CE1 (`"main"`): the first device's glyph in its tone, a count
// badge when two or more are in reach. Both: a yellow dot while a device
// asks to pair, else a primary one for unread messages; CE2 also a peach
// dot when a device in reach is low. Strangers in reach with nothing
// paired: the outlined glyph (the menu offers Pair). Hover opens the menu,
// a click pins it; the launcher's device rows pin it too. Empty (no layout
// space) while the connect app is off or nothing is paired, asking or in reach.
//   info:    ConnectInfo (default: live)
//   popouts: the bar's BarPopoutState (null: no popout, e.g. the gallery)
Item {
    id: root

    property var info: Connect.info
    property var popouts: null

    readonly property bool main: info?.look === "main"
    readonly property int reach: P.inReach(info).length
    readonly property var device: P.main(info)
    readonly property bool unpaired: P.listed(info).length === 0
    readonly property bool empty: P.empty(info)
    readonly property string dot: P.dot(info)
    readonly property bool lowDot: !main && P.anyLow(info)

    implicitHeight: main ? Look.barPillWidth : Look.barPillWidth + Look.space.md

    function centre(): real {
        return root.mapToItem(null, 0, root.height / 2).y;
    }
    function pin(): void {
        if (root.popouts !== null)
            root.popouts.pin("connect", "connect", null, root.centre());
    }

    Accessible.role: Accessible.Button
    Accessible.name: "Connect, " + (root.reach > 0 ? root.reach + " in reach" : "none in reach")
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

    // The glyph's box: the dots sit on its corners.
    Item {
        id: glyphBox
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.main ? (root.height - height) / 2 : Look.space.xs
        width: Look.barPillWidth
        height: root.main ? Look.barPillWidth : Look.barIconSize + Look.space.sm

        Icon {
            anchors.centerIn: parent
            name: root.main && !root.unpaired ? ConnectLook.glyph(root.device) : "devices"
            size: Look.barIconSize
            filled: !root.unpaired
            color: root.unpaired ? Theme.onSurfaceVariant : root.main ? ConnectLook.tone(root.device) : root.reach > 0 ? Theme.onSurfaceVariant : Theme.outline
        }

        Dot {
            visible: root.dot !== ""
            y: root.main ? Look.space.xs / 2 : 0
            color: ConnectLook.dotColor(root.dot)
        }
        Dot {
            visible: root.lowDot
            y: parent.height - height
            color: Theme.peach
        }

        // CE1's count badge.
        Rectangle {
            visible: root.main && root.reach > 1
            x: parent.width - width - Look.space.xs / 2
            y: parent.height - height - Look.space.xs / 2
            width: Math.max(height, badge.implicitWidth + Look.space.xs)
            height: Look.space.lg
            radius: Look.radiusFull
            color: Theme.surfaceContainerHighest
            border.width: Look.stroke.ring
            border.color: Look.surfaceColor(Look.barLevel)

            Label {
                id: badge
                anchors.centerIn: parent
                role: "caption"
                font.weight: Font.Medium
                tabular: true
                text: root.reach
            }
        }
    }

    // CE2's count.
    Label {
        visible: !root.main
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: glyphBox.bottom
        role: "label"
        tabular: true
        color: root.reach > 0 ? Theme.onSurface : Theme.outline
        text: root.reach > 0 ? root.reach : "–"
    }

    component Dot: Rectangle {
        x: glyphBox.width - width - Look.space.xs / 2 - (root.main ? 0 : Look.space.sm)
        width: Look.sharingDot
        height: Look.sharingDot
        radius: Look.radiusFull
        border.width: Look.stroke.ring
        border.color: Look.surfaceColor(Look.barLevel)
    }
}
