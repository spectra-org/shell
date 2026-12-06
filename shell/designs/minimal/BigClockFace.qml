import QtQuick
import "blocks"

// The big clock's content (163): the lock's large clock and date (LockEntry,
// as on the split lock) in a room big enough to drift in. The room is fixed
// for a screen size (a window that resizes jumps on Hyprland); the face moves
// inside it a few px per minute.
//   screenW, screenH: the screen it shows on (the drift range is a share of it)
//   offset:           {x, y} px from the centre (BigClock.driftAt)
//   range:            the drift range as a share of the screen (0: centred)
Item {
    id: root

    property int screenW: 2560
    property int screenH: 1440
    property real range: 0.1
    property var offset: ({
            x: 0,
            y: 0
        })
    readonly property Item face: face

    readonly property int rangeX: Math.round(screenW * range)
    readonly property int rangeY: Math.round(screenH * range)

    width: face.width + 2 * rangeX
    height: face.height + 2 * rangeY

    Column {
        id: face

        x: root.rangeX + (root.offset?.x ?? 0)
        y: root.rangeY + (root.offset?.y ?? 0)
        spacing: Look.space.lg

        // Once a minute a few px: a slow glide, never a jump.
        Behavior on x {
            LargeAnim {}
        }
        Behavior on y {
            LargeAnim {}
        }

        LockEntry {
            anchors.horizontalCenter: parent.horizontalCenter
            name: "clock"
            large: true
        }
        LockEntry {
            anchors.horizontalCenter: parent.horizontalCenter
            name: "date"
            large: true
        }
    }
}
