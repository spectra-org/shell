import QtQuick
import QtQuick.Layouts
import "../../../core"
import "../../../modules/connect/connect.js" as P
import ".."
import "../blocks"

// A device in reach that is not paired (the popout while nothing is
// paired): its glyph, name, and Pair; once asked, "accept on the phone"
// with the key both sides show, and Cancel.
//   device: the device (ConnectDevice)
//   act(string op): "pair" or "reject" (cancels ours)
RowLayout {
    id: root

    property var device: null
    readonly property bool asked: P.requested(device)

    signal act(string op)

    spacing: Look.space.md

    Rectangle {
        Layout.alignment: Qt.AlignTop
        implicitWidth: Look.control.sm
        implicitHeight: Look.control.sm
        radius: Look.radiusFull
        color: Theme.surfaceContainerHigh

        Icon {
            anchors.centerIn: parent
            name: root.device?.kind === "tablet" ? "tablet_android" : "smartphone"
            size: Look.icon.md
            color: Theme.onSurfaceVariant
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 0

        Label {
            Layout.fillWidth: true
            role: "bodyStrong"
            elide: Text.ElideRight
            text: root.device?.name ?? ""
        }
        Label {
            Layout.fillWidth: true
            role: "bodySmall"
            color: Theme.onSurfaceVariant
            wrapMode: Text.Wrap
            textFormat: Text.StyledText
            text: root.asked ? "Requested… accept on the phone" + (root.device?.key ? "; key <b>" + P.key(root.device) + "</b>" : "") : "Not paired"
        }
    }

    Button {
        Layout.alignment: Qt.AlignVCenter
        size: "sm"
        kind: root.asked ? "tonal" : "filled"
        text: root.asked ? "Cancel" : "Pair"
        onClicked: root.act(root.asked ? "reject" : "pair")
    }
}
