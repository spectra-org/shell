import QtQuick
import QtQuick.Layouts
import ".."
import "../../../core"
import "../blocks"

// A row of the battery popout: a glyph, what (quiet) and its value.
//   icon, key, value: the glyph, the name, the value ("" = none)
//   warn: the whole row in error (a warning line)
RowLayout {
    id: row

    property string icon: ""
    property string key: ""
    property string value: ""
    property bool warn: false

    spacing: Look.space.md

    Icon {
        name: row.icon
        size: Look.icon.md
        color: row.warn ? Theme.error : Theme.onSurfaceVariant
    }
    Label {
        Layout.fillWidth: true
        role: "body"
        elide: Text.ElideRight
        color: row.warn ? Theme.error : Theme.onSurfaceVariant
        text: row.key
    }
    Label {
        visible: row.value !== ""
        role: "bodyStrong"
        tabular: true
        text: row.value
    }
}
