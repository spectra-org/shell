import QtQuick
import Spectra

// The popout: each window on the workspace, its glyph and app class.
Column {
    id: root

    property var plugin
    readonly property var look: Spectra.look

    Windows {
        id: wins
        monitor: root.plugin?.monitor ?? ""
        max: 20
    }

    width: 240
    spacing: look.space.xs

    Text {
        text: "Workspace " + wins.workspace
        color: Spectra.theme.onSurface
        font.pixelSize: root.look.type.title.size
        font.weight: root.look.type.title.weight
        font.family: root.look.fontFamily
    }
    Repeater {
        model: wins.all

        Row {
            required property var modelData
            spacing: root.look.space.md

            Glyph {
                name: modelData.icon
                filled: modelData.focused
                color: modelData.focused ? Spectra.theme.primary : Spectra.theme.onSurfaceVariant
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: modelData.class || "?"
                color: Spectra.theme.onSurface
                font.pixelSize: root.look.type.body.size
                font.family: root.look.fontFamily
            }
        }
    }
    Text {
        visible: wins.all.length === 0
        text: "No windows"
        color: Spectra.theme.onSurfaceVariant
        font.pixelSize: root.look.type.body.size
        font.family: root.look.fontFamily
    }
}
