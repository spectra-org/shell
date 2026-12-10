import QtQuick
import QtQuick.Layouts
import ".."
import "../../../core"
import "../blocks"

// A popout's header row: a glyph (optional), the title and a switch.
//   icon, title, checked; quiet: the title in body type (airplane row)
//   toggled(): the switch asks to flip
RowLayout {
    id: row

    property string icon: ""
    property string title: ""
    property bool checked: false
    property bool quiet: false
    signal toggled

    spacing: Look.space.md
    implicitHeight: Look.control.sm

    Icon {
        visible: row.icon !== ""
        Layout.leftMargin: Look.space.xs
        name: row.icon
        size: Look.icon.md
        filled: true
        color: row.checked ? Theme.primary : Theme.onSurfaceVariant
    }
    Label {
        Layout.fillWidth: true
        Layout.leftMargin: row.icon === "" ? Look.space.xs : 0
        role: row.quiet ? "body" : "title"
        text: row.title
    }
    Switch {
        checked: row.checked
        accessibleName: row.title
        onToggled: row.toggled()
    }
}
