import QtQuick
import "../../../core"
import ".."
import "../blocks"

// The Nextcloud entry's glyph for one kind (NB1): syncing on a
// primaryContainer circle with a turning arc; a conflict yellow with its
// count; an error red; the sign-in a red key with "!"; paused dim with a
// pause mark; idle (show "always") a dim cloud_done.
//   kind:      Nextcloud.kind
//   conflicts: the conflict count (the badge)
//   turning:   the arc turns (off in the gallery: a still frame)
//   plain:     a glyph of the status pill: no circle, a slot's size, the
//              arc inside it
Item {
    id: root

    property string kind: "idle"
    property int conflicts: 0
    property bool turning: true
    property bool plain: false

    readonly property bool syncing: kind === "syncing"
    readonly property color tint: kind === "idle" ? Theme.onSurfaceVariant : NextcloudWords.tone(kind)

    implicitWidth: plain ? Look.barWsSlot : Look.barPillWidth
    implicitHeight: implicitWidth

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        visible: root.syncing && !root.plain
        color: Theme.primaryContainer
    }
    Ring {
        id: arc
        visible: root.syncing
        anchors.centerIn: parent
        size: parent.width - 2
        thickness: 2
        value: 0.25
        accent: Theme.primary
        track: "transparent"

        RotationAnimator on rotation {
            running: root.syncing && root.turning
            from: 0
            to: 360
            duration: 1200
            loops: Animation.Infinite
        }
    }
    Icon {
        anchors.centerIn: parent
        name: NextcloudWords.glyph(root.kind)
        size: Look.barIconSize
        filled: root.kind !== "idle"
        color: root.syncing ? (root.plain ? Theme.primary : Theme.onPrimaryContainer) : root.tint
    }
    NextcloudBadge {
        visible: root.kind === "conflict" || root.kind === "signin" || root.kind === "paused"
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.rightMargin: root.plain ? 0 : -Look.space.xs / 2
        anchors.topMargin: root.plain ? 0 : -Look.space.xs / 2
        tone: root.tint
        text: root.kind === "conflict" ? String(root.conflicts) : "!"
        glyph: root.kind === "paused" ? "pause" : ""
    }
}
