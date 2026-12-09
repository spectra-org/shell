import QtQuick
import QtQuick.Layouts
import "../../../core"
import ".."
import "../blocks"

// A pairing request on top of the popout (PP1): who asks, Accept and
// Reject. kdeconnectd does not hand out the verification key, so the
// line says where to compare instead.
//   device: the asking device
//   answered(bool accept)
Rectangle {
    id: root

    property var device: null

    signal answered(bool accept)

    implicitHeight: col.implicitHeight + 2 * Look.space.md
    radius: Look.radiusSmall
    color: Theme.primaryContainer

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: Look.space.md
        spacing: Look.space.sm

        Label {
            Layout.fillWidth: true
            role: "bodyStrong"
            color: Theme.onPrimaryContainer
            elide: Text.ElideRight
            text: (root.device?.name ?? "A device") + " wants to pair"
        }
        Label {
            Layout.fillWidth: true
            role: "bodySmall"
            color: Theme.onPrimaryContainer
            wrapMode: Text.Wrap
            text: "Accept only if you asked on the phone; it shows the same request."
        }
        RowLayout {
            spacing: Look.space.sm

            Button {
                size: "sm"
                text: "Accept"
                onClicked: root.answered(true)
            }
            Button {
                size: "sm"
                kind: "tonal"
                text: "Reject"
                onClicked: root.answered(false)
            }
        }
    }
}
