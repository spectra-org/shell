import QtQuick
import "../../../core"
import "../../../modules/phone"
import "../../../modules/phone/connect.js" as P
import ".."
import "../blocks"

// The bar's one "connect" entry (175). CE2 (`[connect.bar] look =
// "devices"`): the devices glyph, dim with none in reach. CE1 (`"main"`):
// the first device's glyph in its tone, a count badge when two or more are
// in reach. Both: a yellow dot while a
// device asks to pair, else a primary one for unread messages; CE2 also a
// peach dot when a device in reach is low. Strangers in reach with nothing
// paired: the outlined glyph (the menu offers Pair). Hover opens the menu,
// a click pins it; the launcher's device rows pin it too. Empty (no layout
// space) while the connect app is off or nothing is paired, asking or in reach.
//   info:    ConnectInfo (default: live)
//   popouts: the bar's BarPopoutState (null: no popout, e.g. the gallery)
//   ground:  the colour behind it (the dots' and the badge's rim)
//   box:     the glyph's square (a slot of the status pill when grouped)
//   monitor: the bar's screen (the launcher's device row pins the menu there)
Item {
    id: root

    property var info: Connect.info
    property var popouts: null
    property color ground: Look.surfaceColor(Look.barLevel)
    property real box: Look.barPillWidth
    property string monitor: ""

    readonly property bool main: info?.look === "main"
    readonly property int reach: P.inReach(info).length
    readonly property var device: P.main(info)
    readonly property bool unpaired: P.listed(info).length === 0
    readonly property bool empty: P.empty(info)
    readonly property string dot: P.dot(info)
    readonly property bool lowDot: !main && P.anyLow(info)

    implicitHeight: box

    readonly property var menu: ({
            view: "connect-popout"
        })

    function centre(): real {
        return root.mapToItem(null, 0, root.height / 2).y;
    }
    function pin(): void {
        if (root.popouts !== null)
            root.popouts.pin("view", "connect", root.menu, root.centre());
    }

    Accessible.role: Accessible.Button
    Accessible.name: "Connect, " + (root.reach > 0 ? root.reach + " in reach" : "none in reach")
    Accessible.onPressAction: root.pin()

    Connections {
        target: Connect
        function onPopoutRequested(monitor: string) {
            if (!root.empty && (monitor === "" || monitor === root.monitor))
                root.pin();
        }
    }

    HoverHandler {
        onHoveredChanged: {
            if (root.popouts === null)
                return;
            if (hovered)
                root.popouts.hover("view", "connect", root.menu, root.centre());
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
        anchors.verticalCenter: parent.verticalCenter
        width: root.box
        height: root.box

        Icon {
            anchors.centerIn: parent
            name: root.main && !root.unpaired ? ConnectLook.glyph(root.device) : "devices"
            size: Look.barIconSize
            filled: !root.unpaired
            color: root.unpaired ? Theme.onSurfaceVariant : root.main ? ConnectLook.tone(root.device) : root.reach > 0 ? Theme.onSurfaceVariant : Theme.outline
        }

        Dot {
            visible: root.dot !== ""
            y: Look.space.xs / 2
            color: ConnectLook.dotColor(root.dot)
        }
        Dot {
            visible: root.lowDot
            y: parent.height - height - Look.space.xs / 2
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
            border.color: root.ground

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

    component Dot: Rectangle {
        x: glyphBox.width - width - Look.space.xs / 2
        width: Look.sharingDot
        height: Look.sharingDot
        radius: Look.radiusFull
        border.width: Look.stroke.ring
        border.color: root.ground
    }
}
