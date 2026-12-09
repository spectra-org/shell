import QtQuick
import QtQuick.Layouts
import "../../../core"
import ".."
import "../blocks"

// A page with one big glyph and why: no fingers yet, no reader, the
// reader busy, permission needed. Centred in its space.
//   icon, title, text, tip ("" = none)
ColumnLayout {
    id: root

    property string icon: ""
    property string title: ""
    property string text: ""
    property string tip: ""

    spacing: Look.space.md

    Item {
        Layout.fillHeight: true
    }
    Rectangle {
        Layout.alignment: Qt.AlignHCenter
        implicitWidth: FingerprintLook.big
        implicitHeight: FingerprintLook.big
        radius: Look.radiusFull
        color: Theme.surfaceContainerHighest

        Icon {
            anchors.centerIn: parent
            name: root.icon
            size: FingerprintLook.bigGlyph
            color: Theme.onSurfaceVariant
        }
    }
    Label {
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: Look.space.xs
        role: "headline"
        text: root.title
    }
    Label {
        Layout.alignment: Qt.AlignHCenter
        Layout.maximumWidth: FingerprintLook.text
        visible: root.text !== ""
        paragraph: true
        wrapMode: Text.Wrap
        horizontalAlignment: Text.AlignHCenter
        color: Theme.onSurfaceVariant
        text: root.text
    }
    Rectangle {
        Layout.alignment: Qt.AlignHCenter
        Layout.maximumWidth: FingerprintLook.text + Look.space.xl
        Layout.preferredWidth: tipText.implicitWidth + 2 * Look.space.md
        implicitHeight: tipText.implicitHeight + 2 * Look.space.md
        visible: root.tip !== ""
        radius: Look.radiusSmall
        color: Theme.surface

        Label {
            id: tipText
            anchors.fill: parent
            anchors.margins: Look.space.md
            role: "bodySmall"
            paragraph: true
            wrapMode: Text.Wrap
            textFormat: Text.StyledText
            color: Theme.outline
            text: root.tip
        }
    }
    Item {
        Layout.fillHeight: true
    }
}
