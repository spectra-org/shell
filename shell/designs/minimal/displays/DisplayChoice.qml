import QtQuick
import "../../../core"
import ".."
import "../blocks"

// A drop-down pill (resolution, refresh, scale, mirror): the value and a
// chevron; a click opens the list under it (above it with `up`), a pick
// closes it.
//   options: [{text, value}]; value: the current one; icon: a leading glyph
//   up: open upwards; picked(value)
Item {
    id: root

    property var options: []
    property var value
    property string icon: ""
    property bool up: false
    property bool open: false
    readonly property var current: options.find(o => JSON.stringify(o.value) === JSON.stringify(value)) ?? null

    signal picked(var value)

    implicitWidth: row.implicitWidth + Look.space.md + Look.space.sm
    implicitHeight: Look.control.sm
    z: open ? 10 : 0

    Rectangle {
        anchors.fill: parent
        radius: Look.radiusSmall
        color: Theme.surface

        Row {
            id: row
            anchors.verticalCenter: parent.verticalCenter
            x: Look.space.md
            spacing: Look.space.xs

            Icon {
                visible: root.icon !== ""
                anchors.verticalCenter: parent.verticalCenter
                name: root.icon
                size: Look.icon.sm
                color: Theme.outline
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                role: "body"
                text: root.current?.text ?? "—"
            }
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: root.open ? "expand_less" : "expand_more"
                size: Look.icon.md
                color: Theme.outline
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.open = !root.open
        }
    }

    Surface {
        visible: root.open
        x: root.width - width
        y: root.up ? -height - Look.space.xs : root.height + Look.space.xs
        width: Math.max(root.width, Look.fieldWidth / 2)
        height: Math.min(root.options.length, 6) * Look.control.sm + 2 * Look.space.xs
        level: "highest"
        floating: true
        radius: Look.radiusSmall

        StyledListView {
            anchors.fill: parent
            anchors.margins: Look.space.xs
            clip: true
            model: root.options

            delegate: ListRow {
                required property var modelData
                width: ListView.view.width
                height: Look.control.sm
                radius: Look.radiusSmall
                selected: JSON.stringify(modelData.value) === JSON.stringify(root.value)
                Accessible.name: modelData.text
                onClicked: {
                    root.open = false;
                    root.picked(modelData.value);
                }

                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    x: Look.space.md
                    role: "body"
                    color: parent.fg
                    text: parent.modelData.text
                }
            }
        }
    }
}
