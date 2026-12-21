import QtQuick
import Spectra

// PW1: one glyph per window on this monitor's shown workspace, the
// focused one filled, in a pill; a click opens the popout.
Item {
    id: root

    property var plugin
    readonly property var look: Spectra.look

    Windows {
        id: wins
        monitor: root.plugin?.monitor ?? ""
        max: root.plugin?.settings?.max ?? 5
    }

    implicitWidth: look.barPillWidth
    implicitHeight: column.implicitHeight + 2 * look.space.xs

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: Spectra.theme.surfaceContainerHigh
    }

    Column {
        id: column
        anchors.centerIn: parent
        spacing: root.look.space.xs

        Repeater {
            model: wins.shown

            Glyph {
                required property var modelData
                name: modelData.icon
                filled: modelData.focused
                size: root.look.barIconSize
                color: modelData.focused ? Spectra.theme.primary : Spectra.theme.onSurfaceVariant
            }
        }
        Glyph {
            visible: wins.shown.length === 0
            name: "check_box_outline_blank"
            size: root.look.barIconSize
            color: Spectra.theme.outline
        }
        Text {
            visible: wins.more > 0
            width: root.look.barPillWidth
            horizontalAlignment: Text.AlignHCenter
            text: "+" + wins.more
            color: Spectra.theme.onSurfaceVariant
            font.pixelSize: root.look.type.caption.size
            font.family: root.look.fontFamily
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.plugin?.openPopout()
    }
}
