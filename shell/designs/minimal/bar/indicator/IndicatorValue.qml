import QtQuick
import "../../../../core"
import "../../blocks"
import "../.."

// The value look, a reading: the glyph (tertiary) over the label in a pill
// (the item's suggested `look`, the weather).
//   indicator: the BarIndicator it draws
Pill {
    id: root

    required property var indicator
    readonly property bool off: indicator.it.tone === "off"

    thickness: Look.barPillWidth
    spacing: 0

    Icon {
        visible: name !== ""
        name: root.indicator.it.icon
        size: Look.barIconSize
        filled: true
        color: root.off ? Theme.outline : Theme.tertiary
    }
    Label {
        role: "caption"
        tabular: true
        color: root.off ? Theme.outline : Theme.onSurface
        text: root.indicator.it.label
    }
}
