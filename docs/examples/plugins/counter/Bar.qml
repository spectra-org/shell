import QtQuick
import Spectra

// The program's count in a pill; a click sends it one more.
Rectangle {
    id: root

    property var plugin

    implicitWidth: Spectra.look.barPillWidth
    implicitHeight: Spectra.look.control.sm
    radius: width / 2
    color: Spectra.theme.surfaceContainerHigh

    Text {
        anchors.centerIn: parent
        text: root.plugin.data?.count ?? "…"
        color: Spectra.theme.primary
        font.pixelSize: Spectra.look.type.title.size
        font.family: Spectra.look.fontFamily
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.plugin.send(1)
    }
}
