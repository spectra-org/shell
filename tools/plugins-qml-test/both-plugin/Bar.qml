import QtQuick
import Spectra

// The program's data in a pill; a click sends the program a message.
Rectangle {
    id: root

    property var plugin

    implicitWidth: Spectra.look.barPillWidth
    implicitHeight: Spectra.look.control.sm
    radius: width / 2
    color: Spectra.theme.primaryContainer

    Text {
        anchors.centerIn: parent
        text: root.plugin.data?.label ?? "…"
        color: Spectra.theme.onPrimaryContainer
        font.pixelSize: Spectra.look.type.body.size
        font.family: Spectra.look.fontFamily
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.plugin.send({
            click: "left"
        })
    }

    Connections {
        target: root.plugin
        function onDataChanged() {
            root.plugin.log("data " + JSON.stringify(root.plugin.data));
        }
    }
}
