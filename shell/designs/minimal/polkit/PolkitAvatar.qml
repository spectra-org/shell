import QtQuick
import "../../../core"
import "../blocks"
import ".."

// An identity's initial in a circle (primary; tertiary for the others in
// a list).
//   name, tertiary
Rectangle {
    id: root

    property string name: ""
    property bool tertiary: false

    width: PolkitLook.avatar
    height: width
    radius: width / 2
    color: tertiary ? Theme.tertiary : Theme.primary

    Label {
        anchors.centerIn: parent
        role: "bodyStrong"
        color: root.tertiary ? Theme.onTertiary : Theme.onPrimary
        text: (root.name.trim()[0] ?? "?").toUpperCase()
    }
}
