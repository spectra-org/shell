import QtQuick
import Spectra

// Opens its popout through the api shortly after loading, as a click on a
// real plugin would (the check has no pointer on this entry).
Rectangle {
    id: root

    property var plugin

    implicitWidth: Spectra.look.barIconSize
    implicitHeight: Spectra.look.barIconSize
    radius: Spectra.look.radiusSmall
    color: Spectra.theme.tertiary

    Timer {
        interval: 2000
        running: true
        onTriggered: root.plugin.openPopout()
    }
}
