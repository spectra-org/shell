pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "blocks"

// The split lock layout: the large clock, the date and the
// password field on the left over the wallpaper (LockClockGroup, also
// the big clock's face); the cards in a
// dashboard drawer joined to the right screen edge (SideDrawer, as the
// history drawer and the docked panel), which slides out with the
// lock-in and back with the unlock. Off the input monitor: the clock and
// date only, no dashboard.
// On a small screen the same layout, one size down: the left group and
// the drawer with every card drawn at `smallScale` (Look's density is one
// for all screens, this is per monitor); with the compact density on, the
// cards are a step down already: the drawer only narrows.
//   entries: the entry names (LockView)
//   input:   this monitor takes the password
//   dashOpen: the dashboard is out
//   dashAnimated: false: it is out or in at once
//   (read) small: below `[look] compact_below` (LockClockGroup)
//   (read) mover: what LockMotion moves (the left group)
Item {
    id: root

    property var entries: []
    property bool input: true
    property bool dashOpen: true
    property bool dashAnimated: true
    readonly property bool small: left.small
    // The gallery's stand-ins (LockEntry.fakes).
    property var fakes: null
    readonly property Item mover: left.column

    readonly property var leftNames: entries.filter(e => e === "clock" || e === "date" || e === "password")
    readonly property var dashNames: entries.filter(e => e !== "clock" && e !== "date" && e !== "password")

    // Small: the drawer ~390 px (456 before the scale), every card's
    // content on its lines.
    readonly property real smallScale: left.smallScale
    readonly property bool compactLook: Look.compact === true
    readonly property real fit: small && !compactLook ? smallScale : 1
    // The drawer's width before `fit`: with the compact density the cards'
    // own width (Look.lockCardWidth) plus the margins.
    readonly property real dashWidth: !small ? Look.lockDashWidth : compactLook ? Look.lockCardWidth + 2 * Look.space.lg : Look.lockDashWidth - Look.space.xl
    readonly property real dashMargin: small && compactLook ? Look.space.lg : Look.space.xl

    LockClockGroup {
        id: left
        anchors.fill: parent
        names: root.leftNames
    }

    SideDrawer {
        id: dash
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        fullWidth: Math.round(root.dashWidth * root.fit)
        level: "low"
        animated: root.dashAnimated
        shown: root.input && root.dashOpen && root.dashNames.length > 0

        // The cards at their own size, scaled to the drawer.
        Item {
            width: root.dashWidth
            height: dash.height / root.fit
            scale: root.fit
            transformOrigin: Item.TopLeft

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: root.dashMargin
                spacing: Look.space.md

                Repeater {
                    model: root.input ? root.dashNames : []

                    LockEntry {
                        required property string modelData
                        Layout.fillWidth: true
                        name: modelData
                        fakes: root.fakes
                    }
                }

                Item {
                    Layout.fillHeight: true
                }
            }
        }
    }
}
