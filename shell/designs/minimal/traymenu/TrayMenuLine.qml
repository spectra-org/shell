import QtQuick
import "../../../core"
import ".."

// A tray menu's thin divider line (separators, under a submenu's title).
Item {
    height: 2 * Look.space.xs + Look.stroke.hairline

    Rectangle {
        x: Look.space.sm
        width: parent.width - 2 * Look.space.sm
        height: Look.stroke.hairline
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.outlineVariant
    }
}
