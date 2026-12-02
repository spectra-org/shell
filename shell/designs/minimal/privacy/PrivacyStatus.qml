import QtQuick
import "../../../core"
import ".."
import "../blocks"

// The privacy card's status pill: "In use" (peach), "Blocked" (error on
// errorContainer) or "Not in use" (quiet).
//   status: "used" | "blocked" | "idle"
Rectangle {
    id: root

    property string status: "idle"

    readonly property color fg: status === "blocked" ? Theme.error : status === "used" ? Theme.peach : Theme.onSurfaceVariant

    implicitWidth: label.implicitWidth + 2 * Look.space.sm
    implicitHeight: Look.icon.lg
    radius: Look.radiusFull
    color: status === "blocked" ? Theme.errorContainer : status === "used" ? Qt.alpha(Theme.peach, Look.privacyStatusTint) : Look.surfaceColor("high")

    Label {
        id: label
        anchors.centerIn: parent
        role: "label"
        color: root.fg
        text: root.status === "blocked" ? "Blocked" : root.status === "used" ? "In use" : "Not in use"
    }
}
