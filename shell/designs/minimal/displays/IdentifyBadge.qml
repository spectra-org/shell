import QtQuick
import "../../../core"
import ".."
import "../blocks"

// Identify (182): a monitor's map number, big, its name and mode under it.
//   output: the monitor (from state.displays.outputs)
Column {
    id: root

    property var output: null

    spacing: Look.space.md

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        width: Look.ringSize * 1.5
        height: width
        radius: width / 2
        color: Theme.primary

        Label {
            anchors.centerIn: parent
            role: "hero"
            color: Theme.onPrimary
            text: root.output?.number ?? ""
        }
    }
    Label {
        anchors.horizontalCenter: parent.horizontalCenter
        role: "headline"
        text: root.output ? (root.output.panel ? "Built-in" : root.output.model || root.output.now.output) : ""
    }
    Label {
        anchors.horizontalCenter: parent.horizontalCenter
        role: "body"
        color: Theme.onSurfaceVariant
        text: root.output ? root.output.now.output + " · " + root.output.now.mode.width + "×" + root.output.now.mode.height + " · " + Math.round(root.output.now.mode.refresh) + " Hz" : ""
    }
}
