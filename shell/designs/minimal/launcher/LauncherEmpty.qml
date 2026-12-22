import QtQuick
import ".."
import "../../../core"
import "../blocks"

// The launcher's "No results" (Caelestia's empty state): a large symbol, a
// line and a hint; it grows in when `empty` turns true.
Column {
    id: root

    property bool empty: false

    spacing: Look.space.sm
    scale: empty ? 1 : 0.5
    visible: empty
    Behavior on scale {
        SpatialAnim {}
    }

    Icon {
        anchors.horizontalCenter: parent.horizontalCenter
        name: "manage_search"
        size: Look.launcherEmptyIcon
        color: Theme.onSurfaceVariant
    }
    Label {
        anchors.horizontalCenter: parent.horizontalCenter
        role: "title"
        text: "No results"
    }
    Label {
        anchors.horizontalCenter: parent.horizontalCenter
        role: "bodySmall"
        color: Theme.onSurfaceVariant
        text: "Try searching for something else"
    }
}
