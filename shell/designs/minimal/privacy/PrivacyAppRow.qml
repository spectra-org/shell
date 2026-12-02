import QtQuick
import Quickshell
import "../../../core"
import ".."
import "../blocks"

// An app in the privacy card: its icon (from its desktop entry, found by
// `appId` or its name; else `glyph`), its name, and what it does.
//   name:  the app's name
//   appId: an id for its icon ("": look up the name)
//   glyph: the fallback symbol
//   note:  on the right ("recording", "hears silence", "camera open")
Rectangle {
    id: root

    property string name: ""
    property string appId: ""
    property string glyph: "apps"
    property string note: ""

    readonly property var entry: DesktopEntries.heuristicLookup(appId !== "" ? appId : name)
    readonly property string iconPath: {
        const i = entry?.icon ?? "";
        return i === "" ? "" : i.startsWith("/") ? "file://" + i : AppIcons.source(i);
    }

    implicitHeight: Look.control.md
    radius: Look.radiusSmall
    color: Look.surfaceColor("high")

    Item {
        id: iconBox
        x: Look.space.md
        anchors.verticalCenter: parent.verticalCenter
        width: Look.icon.md
        height: Look.icon.md

        Image {
            id: appIcon
            anchors.fill: parent
            source: root.iconPath
            sourceSize: Qt.size(Look.icon.md * 2, Look.icon.md * 2)
            fillMode: Image.PreserveAspectFit
            smooth: true
        }
        Icon {
            anchors.centerIn: parent
            visible: appIcon.status !== Image.Ready
            name: root.glyph
            size: Look.icon.md
            color: Theme.onSurfaceVariant
        }
    }

    Label {
        anchors.left: iconBox.right
        anchors.leftMargin: Look.space.md
        anchors.right: note.left
        anchors.rightMargin: Look.space.sm
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        text: root.name
    }
    Label {
        id: note
        anchors.right: parent.right
        anchors.rightMargin: Look.space.md
        anchors.verticalCenter: parent.verticalCenter
        role: "bodySmall"
        color: Theme.onSurfaceVariant
        text: root.note
    }
}
