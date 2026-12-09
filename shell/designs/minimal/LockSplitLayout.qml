pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "blocks"

// The split lock layout: the large clock, the date and the
// password field on the left over the wallpaper; the cards in a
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
//   small:   the screen is below `[look] compact_below` (LockView)
//   (read) mover: what LockMotion moves (the left group)
Item {
    id: root

    property var entries: []
    property bool input: true
    property bool dashOpen: true
    property bool small: false
    // The gallery's stand-ins (LockEntry.fakes).
    property var fakes: null
    readonly property Item mover: left

    readonly property var leftNames: entries.filter(e => e === "clock" || e === "date" || e === "password")
    readonly property var dashNames: entries.filter(e => e !== "clock" && e !== "date" && e !== "password")

    // Small: type about one step down (13 → 11 px body) and the drawer
    // ~390 px (456 before the scale), every card's content on its lines.
    readonly property real smallScale: 0.85
    readonly property bool compactLook: Look.compact === true
    readonly property real fit: small && !compactLook ? smallScale : 1
    // The drawer's width before `fit`: with the compact density the cards'
    // own width (Look.lockCardWidth) plus the margins.
    readonly property real dashWidth: !small ? Look.lockDashWidth : compactLook ? Look.lockCardWidth + 2 * Look.space.lg : Look.lockDashWidth - Look.space.xl
    readonly property real dashMargin: small && compactLook ? Look.space.lg : Look.space.xl

    Column {
        id: left

        // Vertical offset from its place, moved by LockMotion.
        property real rise: 0

        x: Math.round(root.width * Look.lockSplitInset)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Look.space.lg
        scale: root.small ? root.smallScale : 1
        transformOrigin: Item.Left
        transform: Translate {
            y: left.rise
        }

        Repeater {
            model: root.leftNames

            LockEntry {
                required property string modelData
                name: modelData
                large: true
            }
        }
    }

    SideDrawer {
        id: dash
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        fullWidth: Math.round(root.dashWidth * root.fit)
        level: "low"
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
