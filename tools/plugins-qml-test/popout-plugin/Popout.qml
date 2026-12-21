import QtQuick
import Spectra

// Says in the plugin's log that the popout slot exists, so the check can
// tell the popout really loaded this file.
Text {
    property var plugin

    text: "pop's popout"
    color: Spectra.theme.onSurface
    font.pixelSize: Spectra.look.type.title.size
    Component.onCompleted: plugin.log("popout shown on " + plugin.monitor)
}
