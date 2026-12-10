import QtQuick
import QtQuick.Layouts
import "../../../core"
import "../../../modules/connect/connect.js" as P
import ".."
import "../blocks"

// A pairing request on top of the popout (PP1): who asks, the verification
// key the phone shows too (kdeconnectd's), Accept and Reject.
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
            textFormat: Text.StyledText
            text: root.device?.key ? "Check that the phone shows the same key: <b>" + P.key(root.device) + "</b>" : "Accept only if you asked on the phone; it shows the same request."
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
