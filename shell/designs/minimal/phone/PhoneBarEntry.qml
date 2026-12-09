import QtQuick
import "../../../core"
import "../../../modules/phone"
import "../../../modules/phone/phone.js" as P
import ".."
import "../blocks"

// The bar's "phone" entry (PB1): one bar slot with the phone's glyph
// (smartphone, mobile_charge while charging, mobile_off dimmed while
// away; peach when low), a yellow dot while a device asks to pair, else a
// primary one for unread messages. Hover
// opens the phone popout, a click or right-click pins it; the launcher's
// phone row pins it too. Empty (no layout space) while the phone app is
// off or no phone is paired.
//   info:    PhoneInfo (default: live)
//   popouts: the bar's BarPopoutState (null: no popout, e.g. the gallery)
Item {
    id: root

    property var info: Phone.info
    property var popouts: null

    readonly property var device: P.main(info)
    readonly property bool empty: info?.enable !== true || (device === null && !P.anyAsking(info))
    readonly property string dot: PhoneLook.dot(info)

    implicitHeight: Look.barPillWidth

    function centre(): real {
        return root.mapToItem(null, 0, root.height / 2).y;
    }
    function pin(): void {
        if (root.popouts !== null)
            root.popouts.pin("phone", "phone", null, root.centre());
    }

    Accessible.role: Accessible.Button
    Accessible.name: (device?.name ?? "Phone") + (P.charge(device) !== null ? ", " + P.charge(device) + " %" : "")
    Accessible.onPressAction: root.pin()

    Connections {
        target: root.popouts
        function onKeyOpen(kind: string) {
            if (kind === "phone" && !root.empty)
                root.pin();
        }
    }

    HoverHandler {
        onHoveredChanged: {
            if (root.popouts === null)
                return;
            if (hovered)
                root.popouts.hover("phone", "phone", null, root.centre());
            else
                root.popouts.unhover("phone");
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
            name: PhoneLook.glyph(root.device)
            size: Look.barIconSize
            filled: true
            color: PhoneLook.tone(root.device)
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
