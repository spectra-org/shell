pragma ComponentBehavior: Bound

import QtQuick
import "../../../../core"
import "../.."
import "../../blocks"

// The plugin list of Settings › Plugins (185 PZ1): a row per plugin, its
// glyph, name and what it has; the selected one tinted; a dot on a failed
// one.
//   list: state.plugins.list; selected: its name; chose(name)
Column {
    id: root

    property var list: []
    property string selected: ""
    signal chose(string name)

    function has(p: var): string {
        const parts = [];
        if (p.program)
            parts.push("program");
        if (p.look)
            parts.push("look");
        return parts.join(" + ") + ((p.slots ?? []).includes("window") ? " · window" : "");
    }
    function failed(p: var): bool {
        return p.health === "stopped" || p.health === "incompatible";
    }

    spacing: Look.space.xs

    Repeater {
        model: root.list

        Rectangle {
            id: r
            required property var modelData
            readonly property bool on: modelData.name === root.selected
            width: root.width
            height: Look.control.lg
            radius: Look.radiusSmall
            color: on ? Theme.secondaryContainer : hover.hovered ? Look.surfaceColor("high") : "transparent"

            HoverHandler {
                id: hover
            }
            TapHandler {
                onTapped: root.chose(r.modelData.name)
            }

            Icon {
                id: glyph
                x: Look.space.md
                anchors.verticalCenter: parent.verticalCenter
                name: r.modelData.look ? "extension" : "terminal"
                size: Look.icon.md
                color: r.on ? Theme.onSecondaryContainer : Theme.onSurfaceVariant
            }
            Column {
                anchors.left: glyph.right
                anchors.leftMargin: Look.space.md
                anchors.right: dot.left
                anchors.rightMargin: Look.space.sm
                anchors.verticalCenter: parent.verticalCenter
                Label {
                    width: parent.width
                    role: "body"
                    elide: Text.ElideRight
                    color: r.on ? Theme.onSecondaryContainer : Theme.onSurface
                    text: r.modelData.name
                }
                Label {
                    width: parent.width
                    role: "caption"
                    elide: Text.ElideRight
                    color: r.on ? Theme.onSecondaryContainer : Theme.onSurfaceVariant
                    text: root.has(r.modelData)
                }
            }
            Rectangle {
                id: dot
                anchors.right: parent.right
                anchors.rightMargin: Look.space.md
                anchors.verticalCenter: parent.verticalCenter
                width: Look.space.sm
                height: width
                radius: width / 2
                color: Theme.error
                visible: root.failed(r.modelData) || (r.modelData.settings ?? []).some(s => (s.error ?? "") !== "")
            }
        }
    }
}
