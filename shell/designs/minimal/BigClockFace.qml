import QtQuick
import "../../modules/lock"
import "blocks"

// The big clock's content (163), the size of the whole screen: the lock's
// clock and date where the split lock draws them on this monitor
// (LockClockGroup with the same entries, the field's room kept but not
// drawn), so locking lays the lock's clock exactly over it. A monitor
// whose lock has no clock: the clock and date in the screen's centre.
// With drift on it moves around that place a few px per minute.
//   screenName:       the monitor (its lock entries, whether it takes the field)
//   screenW, screenH: the screen it shows on
//   offset:           {x, y} px of drift (BigClock.driftAt)
//   (read) box:       the face, the field's room included (the input
//                     region, what slides out)
Item {
    id: root

    property string screenName: ""
    property int screenW: 2560
    property int screenH: 1440
    property var offset: ({
            x: 0,
            y: 0
        })
    readonly property Item box: box

    readonly property var lockNames: Lock.entriesFor(screenName, Lock.showsInputAhead(screenName)).filter(e => e === "clock" || e === "date" || e === "password")
    readonly property bool asLock: lockNames.includes("clock")

    // The face's rect before the drift, and the drift kept on the screen
    // and (to the left) half its inset from the edge, clear of a bar there.
    readonly property var homeRect: asLock ? group.faceRect : ({
            x: (width - centred.width) / 2,
            y: (height - centred.height) / 2,
            w: centred.width,
            h: centred.height
        })
    readonly property int edge: Look.widgetEdge
    readonly property real dx: Math.max(Math.max(edge, homeRect.x / 2) - homeRect.x, Math.min(width - edge - homeRect.x - homeRect.w, offset?.x ?? 0))
    readonly property real dy: Math.max(edge - homeRect.y, Math.min(height - edge - homeRect.y - homeRect.h, offset?.y ?? 0))

    width: screenW
    height: screenH

    // Moves the whole face; once a minute a few px: a slow glide.
    Item {
        id: drift
        width: root.width
        height: root.height
        x: root.dx
        y: root.dy

        Behavior on x {
            LargeAnim {}
        }
        Behavior on y {
            LargeAnim {}
        }

        LockClockGroup {
            id: group
            anchors.fill: parent
            visible: root.asLock
            names: root.lockNames
            ghosts: ["password"]
        }

        Column {
            id: centred
            visible: !root.asLock
            x: (root.width - width) / 2
            y: (root.height - height) / 2
            spacing: Look.space.lg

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

    Item {
        id: box
        x: root.homeRect.x + drift.x
        y: root.homeRect.y + drift.y
        width: root.homeRect.w
        height: root.homeRect.h
    }
}
