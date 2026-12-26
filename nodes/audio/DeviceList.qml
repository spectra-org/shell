import QtQuick
import Quickshell
import Spectra.Design

// The mixer's heading and a row per device; a click on one emits picked(id).
Column {
    id: list

    property string title: ""
    property string empty: ""
    property var model: []
    property var glyph: k => k

    signal picked(int id)

    spacing: 0

    Item {
        width: list.width
        height: Look.icon.lg

        Label {
            x: Look.space.sm
            anchors.verticalCenter: parent.verticalCenter
            role: "label"
            color: Theme.onSurfaceVariant
            text: list.title
        }
    }

    Label {
        visible: list.model.length === 0
        x: Look.space.sm
        height: Look.control.sm
        verticalAlignment: Text.AlignVCenter
        color: Theme.onSurfaceVariant
        text: list.empty
    }

    Repeater {
        // Keyed by id: every audio@1 patch (a volume step) is a new list,
        // and rebuilt rows would drop the pointer and the focus.
        model: ScriptModel {
            values: list.model
            objectProp: "id"
        }

        ListRow {
            id: row
            required property var modelData

            width: list.width
            height: Look.control.sm
            radius: Look.menuRowRadius
            lit: row.modelData.active
            Accessible.name: row.modelData.label + (row.modelData.active ? " (active)" : "")
            onClicked: list.picked(row.modelData.id)

            Icon {
                id: symbol
                x: Look.space.sm
                anchors.verticalCenter: parent.verticalCenter
                name: list.glyph(row.modelData.kind)
                size: Look.menuIconSize
                filled: row.modelData.kind !== "tv"
                color: row.modelData.active ? Theme.primary : Theme.onSurfaceVariant
            }
            Label {
                anchors.left: symbol.right
                anchors.leftMargin: Look.menuGap
                anchors.right: check.left
                anchors.rightMargin: Look.menuGap
                anchors.verticalCenter: parent.verticalCenter
                color: row.fg
                text: row.modelData.label
                elide: Text.ElideRight
                maximumLineCount: 1
            }
            Icon {
                id: check
                anchors.right: parent.right
                anchors.rightMargin: Look.space.sm
                anchors.verticalCenter: parent.verticalCenter
                visible: row.modelData.active
                name: "check"
                size: Look.menuIconSize
                color: Theme.primary
            }
        }
    }
}
