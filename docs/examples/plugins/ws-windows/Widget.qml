import QtQuick
import Spectra

// The desktop widget: the count and the glyphs of the windows on this
// monitor's workspace (the card around it is the shell's).
Row {
    id: root

    property var plugin
    readonly property var look: Spectra.look

    Windows {
        id: wins
        monitor: root.plugin?.monitor ?? ""
        max: root.plugin?.settings?.max ?? 5
    }

    spacing: look.space.md

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: String(wins.all.length)
        color: Spectra.theme.primary
        font.pixelSize: root.look.type.display?.size ?? 32
        font.family: root.look.fontFamily
    }
    Repeater {
        model: wins.shown

        Glyph {
            required property var modelData
            anchors.verticalCenter: parent.verticalCenter
            name: modelData.icon
            filled: modelData.focused
            size: root.look.icon.lg
            color: modelData.focused ? Spectra.theme.primary : Spectra.theme.onSurfaceVariant
        }
    }
}
