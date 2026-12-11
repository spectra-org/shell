import QtQuick
import QtQuick.Layouts
import ".."
import "../../../core"
import "../blocks"

// A popout's header row: a glyph (optional), the title and a switch.
//   icon, title, checked; quiet: the title in body type (airplane block)
//   subtitle, subtitleColor: a caption under the title (optional)
//   toggled(): the switch asks to flip
RowLayout {
    id: row

    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property color subtitleColor: Theme.onSurfaceVariant
    property bool checked: false
    property bool quiet: false
    signal toggled

    spacing: Look.space.md
    implicitHeight: Math.max(Look.control.sm, texts.implicitHeight)

    Icon {
        visible: row.icon !== ""
        Layout.leftMargin: Look.space.xs
        name: row.icon
        size: Look.icon.md
        filled: true
        color: row.checked ? Theme.primary : Theme.onSurfaceVariant
    }
    ColumnLayout {
        id: texts
        Layout.fillWidth: true
        Layout.leftMargin: row.icon === "" ? Look.space.xs : 0
        spacing: 0

        Label {
            Layout.fillWidth: true
            role: row.quiet ? "body" : "title"
            elide: Text.ElideRight
            text: row.title
        }
        Label {
            visible: row.subtitle !== ""
            Layout.fillWidth: true
            role: "caption"
            color: row.subtitleColor
            elide: Text.ElideRight
            text: row.subtitle
        }
    }
    Switch {
        checked: row.checked
        accessibleName: row.title
        onToggled: row.toggled()
    }
}
