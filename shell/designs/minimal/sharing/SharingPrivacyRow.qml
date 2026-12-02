import QtQuick
import "../../../core"
import ".."
import "../blocks"

// One item of "Hidden from this share" (SharingPrivacy): its glyph, name,
// a line and a switch (on = hidden). Shown for this share: a yellow
// outline and line. Locked (not `live`): an outline, a lock and "set in
// config", no switch. Left to a relaxed window share: faded, saying so.
//   item:     a state.share_privacy item
//   position: its place (the key 1..6, shown when `keys`)
//   keys:     opened from the key: the number in front
//   disabled: the hold: shown hidden, the switch can't be used
//   toggled(): the switch asks to flip it
Rectangle {
    id: root

    required property var item
    property int position: 0
    property bool keys: false
    property bool disabled: false

    signal toggled

    readonly property bool locked: !(item.live ?? false)
    readonly property bool hidden: disabled || (item.hidden ?? true)
    readonly property bool overridden: item.source === "override"
    readonly property bool byWindow: item.source === "window"
    // Shown although config hides it: the yellow marks.
    readonly property bool shownNow: overridden && !hidden
    readonly property color accent: shownNow ? Theme.yellow : Theme.onSurfaceVariant
    readonly property string line: {
        if (overridden)
            return hidden ? "Hidden for this share" : "Shown for this share";
        if (byWindow)
            return hidden ? "Hidden in a window share" : "Not in a window share";
        if (locked)
            return (hidden ? "Hidden" : "Shown") + " · set in config";
        return item.hides ?? "";
    }

    implicitHeight: Look.control.lg
    radius: Look.radiusSmall
    color: shownNow || locked ? "transparent" : Look.surfaceColor("high")
    border.width: shownNow || locked ? Look.stroke.hairline : 0
    border.color: shownNow ? Theme.yellow : Theme.outlineVariant

    Row {
        id: lead
        anchors.verticalCenter: parent.verticalCenter
        x: Look.space.md
        spacing: Look.space.md
        opacity: root.byWindow && !root.hidden ? Look.stateLayer.disabled : 1

        // The key that flips it (from the sharePrivacy key).
        Rectangle {
            visible: root.keys
            anchors.verticalCenter: parent.verticalCenter
            width: Look.icon.md
            height: Look.icon.md
            radius: Look.radiusSmall / 2
            color: Look.surfaceColor("highest")

            Label {
                anchors.centerIn: parent
                role: "caption"
                color: Theme.onSurfaceVariant
                text: root.position + 1
            }
        }
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: root.item.icon ?? ""
            size: Look.icon.md
            filled: true
            color: root.accent
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: root.width - lead.x - x - end.width - 2 * Look.space.md

            Label {
                width: parent.width
                role: "bodyStrong"
                elide: Text.ElideRight
                color: root.locked ? Theme.onSurfaceVariant : Theme.onSurface
                text: root.item.label ?? root.item.name ?? ""
            }
            Label {
                width: parent.width
                role: "caption"
                elide: Text.ElideRight
                color: root.shownNow ? Theme.yellow : Theme.outline
                text: root.line
            }
        }
    }

    Item {
        id: end
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: parent.right
        anchors.rightMargin: Look.space.md
        width: Look.switchSize.w
        height: Look.switchSize.h

        Switch {
            visible: !root.locked
            anchors.fill: parent
            enabled: !root.disabled
            checked: root.hidden
            accessibleName: (root.item.label ?? "") + ": hidden from this share"
            onToggled: root.toggled()
        }
        Icon {
            visible: root.locked
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            name: "lock"
            size: Look.icon.sm
            color: Theme.outline
        }
    }
}
