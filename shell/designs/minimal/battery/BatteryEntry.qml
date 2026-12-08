import QtQuick
import ".."
import "../../../core"
import "../../../modules/power"
import "../blocks"

// The bar's `battery` entry (166 BB1): the battery glyph alone, its fill
// level in steps (BatteryTone colours it). Critical: the glyph in error on
// an errorContainer slot. Empty (no layout space) without a laptop battery.
// Hover opens the battery popout; a click (any button) pins it.
//   popouts: the bar's BarPopoutState (null: no popout, e.g. the gallery)
//   info:    the power state shown (default: live, Power.info)
Item {
    id: root

    property var popouts: null
    property var info: Power.info

    readonly property bool empty: !(info?.present ?? false)
    readonly property bool critical: Power.levelOf(info) === "critical"

    implicitWidth: Look.control.sm
    implicitHeight: Look.control.sm

    function centre(): real {
        return root.mapToItem(null, 0, root.height / 2).y;
    }

    Accessible.role: Accessible.Button
    Accessible.name: {
        const p = root.info?.percent ?? 0;
        const t = Power.formatTime(root.info?.time_left_s ?? 0);
        if (Power.charging(root.info))
            return "Battery " + p + "%, charging";
        if (!(root.info?.on_battery ?? false))
            return "Battery " + p + "%, plugged in";
        return "Battery " + p + "%" + (t !== "" ? ", " + t + " left" : "");
    }
    Accessible.onPressAction: pin()

    function pin(): void {
        if (root.popouts !== null)
            root.popouts.pin("battery", "battery", null, root.centre());
    }

    HoverHandler {
        id: hover
        onHoveredChanged: {
            if (root.popouts === null)
                return;
            if (hovered)
                root.popouts.hover("battery", "battery", null, root.centre());
            else
                root.popouts.unhover("battery");
        }
    }
    Component.onDestruction: {
        if (hover.hovered && root.popouts !== null)
            root.popouts.unhover("battery");
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: root.pin()
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        width: Look.control.sm
        height: Look.control.sm
        radius: Look.radiusFull
        color: Theme.errorContainer
        visible: root.critical
    }

    Icon {
        anchors.centerIn: parent
        name: Power.glyphOf(root.info)
        size: Look.barIconSize
        filled: true
        color: tone.glyph
    }

    BatteryTone {
        id: tone
        info: root.info
    }
}
