import QtQuick
import QtQuick.Layouts
import ".."
import "../../../core"
import "../blocks"

// A popout's empty state: a glyph over a short centred text.
ColumnLayout {
    id: root

    property string icon: ""
    property color iconColor: Theme.outline
    property string text: ""

    spacing: Look.space.sm

    Icon {
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: Look.space.lg
        name: root.icon
        size: Look.icon.lg
        filled: true
        color: root.iconColor
    }
    Label {
        Layout.fillWidth: true
        Layout.bottomMargin: Look.space.lg
        Layout.leftMargin: Look.space.sm
        Layout.rightMargin: Look.space.sm
        role: "body"
        color: Theme.onSurfaceVariant
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: root.text
    }
}
