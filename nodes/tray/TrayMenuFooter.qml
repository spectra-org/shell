pragma ComponentBehavior: Bound

import QtQuick
import Spectra.Design
import Spectra.Design.Minimal
import "groups.js" as Groups
import "trayMatch.js" as Match

// The pinned tray menu's own part, under the app's entries (TM1): "Move to
// group" with the item's group, unfolding a radio list of the config's
// named groups and "No group" (tray@1 `place`; the node remembers the
// choice), plus "Use config" once moved by hand; then the tray id as a
// caption. With `[bar.tray] move_menu` off (the default) only the tray id
// shows.
//   item:       tray@1's item
//   cfg:        the bar's tray config (its named groups are the targets)
//   tray:       the tray@1 client
//   placements: the groups set by hand
//   moved():    a group was picked (the menu closes)
Column {
    id: root

    property var item: null
    property var cfg: null
    property var tray: null
    property var placements: []

    signal moved

    readonly property string trayId: (item?.id ?? "").replace(/\s*[\r\n]+\s*/g, " ").trim()
    readonly property var targets: Groups.targets(cfg)
    readonly property bool canMove: cfg?.move_menu === true && targets.length > 0 && trayId !== ""
    readonly property string current: Groups.groupOf(item, cfg, placements)
    readonly property bool placed: placements.some(p => p.app === Match.appKey(trayId))
    property bool open: false

    readonly property real natural: Math.max(canMove ? Look.space.sm + Look.menuIconSize + Look.menuGap + moveM.advanceWidth + Look.menuGap + currentM.advanceWidth + Look.menuGap + Look.menuIconSize + Look.space.sm : 0, canMove ? Look.menuIndent + Look.space.sm + Look.menuIconSize + Look.menuGap + widest.advanceWidth + Look.space.sm : 0, 2 * Look.space.sm + idM.advanceWidth)

    TextMetrics {
        id: moveM
        font: moveLabel.font
        text: moveLabel.text
    }
    TextMetrics {
        id: currentM
        font: currentLabel.font
        text: currentLabel.text
    }
    TextMetrics {
        id: widest
        font: moveLabel.font
        text: root.targets.concat(["No group", "Use config"]).reduce((a, b) => b.length > a.length ? b : a, "")
    }
    TextMetrics {
        id: idM
        font: idLabel.font
        text: idLabel.text
    }

    Line {}

    ListRow {
        visible: root.canMove
        width: root.width
        height: Look.control.sm
        radius: Look.menuRowRadius
        lit: root.open
        Accessible.name: "Move to group, now " + currentLabel.text
        onClicked: root.open = !root.open

        Icon {
            id: moveIcon
            x: Look.space.sm
            anchors.verticalCenter: parent.verticalCenter
            size: Look.menuIconSize
            color: Theme.onSurface
            name: "drive_file_move"
        }
        Label {
            id: moveLabel
            anchors.left: moveIcon.right
            anchors.leftMargin: Look.menuGap
            anchors.verticalCenter: parent.verticalCenter
            text: "Move to group"
            color: Theme.onSurface
            maximumLineCount: 1
        }
        Label {
            id: currentLabel
            anchors.right: chevron.left
            anchors.rightMargin: Look.menuGap
            anchors.verticalCenter: parent.verticalCenter
            role: "caption"
            color: Theme.onSurfaceVariant
            text: root.current !== "" ? root.current : "No group"
            maximumLineCount: 1
        }
        Icon {
            id: chevron
            anchors.right: parent.right
            anchors.rightMargin: Look.space.sm
            anchors.verticalCenter: parent.verticalCenter
            size: Look.menuIconSize
            color: Theme.onSurface
            name: "chevron_right"
            rotation: root.open ? 90 : 0

            Behavior on rotation {
                SpatialAnim {}
            }
        }
    }

    // The targets, indented on a guide line like an inline submenu.
    Item {
        id: fold
        visible: height > 0
        width: root.width
        property real fraction: root.open && root.canMove ? 1 : 0
        height: choices.implicitHeight * fraction
        clip: true

        Behavior on fraction {
            SpatialAnim {}
        }

        Rectangle {
            x: Look.space.md
            y: Look.space.xs
            width: Look.stroke.ring
            height: choices.implicitHeight - 2 * Look.space.xs
            radius: width / 2
            color: Theme.outlineVariant
        }

        Column {
            id: choices
            x: Look.menuIndent
            width: parent.width - Look.menuIndent
            topPadding: Look.space.xs
            bottomPadding: Look.space.xs

            Repeater {
                model: root.targets.concat([""])

                Choice {
                    required property string modelData
                    text: modelData !== "" ? modelData : "No group"
                    glyph: root.current === modelData ? "radio_button_checked" : "radio_button_unchecked"
                    checked: root.current === modelData
                    onClicked: {
                        root.tray.place(root.trayId, modelData);
                        root.open = false;
                        root.moved();
                    }
                }
            }
            Choice {
                visible: root.placed
                text: "Use config"
                glyph: "restart_alt"
                onClicked: {
                    root.tray.forget(root.trayId);
                    root.open = false;
                    root.moved();
                }
            }
        }
    }

    Label {
        id: idLabel
        x: Look.space.sm
        width: root.width - 2 * Look.space.sm
        height: Look.icon.lg
        verticalAlignment: Text.AlignVCenter
        role: "caption"
        color: Theme.onSurfaceVariant
        text: "id: " + root.trayId
        elide: Text.ElideRight
        maximumLineCount: 1
    }

    component Choice: ListRow {
        id: choice
        property string text
        property string glyph
        property bool checked: false

        width: choices.width
        height: Look.control.sm
        radius: Look.menuRowRadius
        Accessible.name: text

        Icon {
            id: mark
            x: Look.space.sm
            anchors.verticalCenter: parent.verticalCenter
            size: Look.menuIconSize
            color: Theme.onSurfaceVariant
            filled: choice.checked
            name: choice.glyph
        }
        Label {
            anchors.left: mark.right
            anchors.leftMargin: Look.menuGap
            anchors.right: parent.right
            anchors.rightMargin: Look.space.sm
            anchors.verticalCenter: parent.verticalCenter
            text: choice.text
            color: Theme.onSurfaceVariant
            elide: Text.ElideRight
            maximumLineCount: 1
        }
    }

    component Line: Item {
        width: root.width
        height: 2 * Look.space.xs + Look.stroke.hairline

        Rectangle {
            x: Look.space.sm
            width: parent.width - 2 * Look.space.sm
            height: Look.stroke.hairline
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.outlineVariant
        }
    }
}
