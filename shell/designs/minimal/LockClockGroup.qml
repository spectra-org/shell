pragma ComponentBehavior: Bound

import QtQuick
import "../../core"

// The split lock's left group: the large clock, the date and the password
// field, one under the other, Look.lockSplitInset from the left edge and
// centred on the full screen (the lock covers the bar and the docks). On a
// screen below `[look] compact_below` (or with the compact density) one
// size down (168). Fill the whole screen with it.
// The big clock (163) draws the same group at the same pixels, so the lock
// lands exactly over it; it keeps the field's room without drawing it
// (`ghosts`).
//   names:  the entries, in order (clock, date, password)
//   ghosts: entries laid out but not drawn
//   (read) small:    one size down on this screen
//   (read) column:   the group (LockMotion moves its `rise`)
//   (read) faceRect: the group's rect in this item after the scale and rise
Item {
    id: root

    property var names: []
    property var ghosts: []

    readonly property var compactBelow: Daemon.state?.look?.compact_below ?? ({
            width: 1600,
            height: 1000
        })
    readonly property bool small: (width > 0 && (width < compactBelow.width || height < compactBelow.height)) || Look.compact === true
    // Type about one step down (13 → 11 px body).
    readonly property real smallScale: 0.85
    readonly property Item column: column
    readonly property var faceRect: {
        const s = column.scale;
        return {
            x: column.x,
            y: column.y + column.height * (1 - s) / 2 + column.rise,
            w: column.width * s,
            h: column.height * s
        };
    }

    Column {
        id: column

        // Vertical offset from its place, moved by LockMotion.
        property real rise: 0

        x: Math.round(root.width * Look.lockSplitInset)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Look.space.lg
        scale: root.small ? root.smallScale : 1
        transformOrigin: Item.Left
        transform: Translate {
            y: column.rise
        }

        Repeater {
            model: root.names

            LockEntry {
                required property string modelData
                readonly property bool ghost: root.ghosts.includes(modelData)
                name: modelData
                large: true
                opacity: ghost ? 0 : 1
                enabled: !ghost
            }
        }
    }
}
