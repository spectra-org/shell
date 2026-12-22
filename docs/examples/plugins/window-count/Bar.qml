import QtQuick
import Spectra

// How many windows are open, in a pill.
Rectangle {
    property var plugin

    implicitWidth: Spectra.look.barPillWidth
    implicitHeight: Spectra.look.control.sm
    radius: width / 2
    color: Spectra.theme.surfaceContainerHigh

    Text {
        anchors.centerIn: parent
        text: Spectra.windows.length
        color: Spectra.theme.primary
        font.pixelSize: Spectra.look.type.title.size
        font.family: Spectra.look.fontFamily
    }
}
