import QtQuick
import "../../../core"
import "../../../modules/displays"
import "../../../modules/settings"
import ".."
import "../blocks"

// The Super+P picker (182 QP1): a tile per choice (Extend, Mirror, Only
// each monitor) with its key, a little picture of the result, the words.
// Super+P again moves along, Enter or a key or a click applies (tried, Keep?
// like Settings), Esc closes.
Surface {
    id: root

    readonly property var options: Displays.pickerOptions
    readonly property var monitors: Displays.outputs

    implicitWidth: tiles.implicitWidth + 2 * Look.space.xl
    implicitHeight: column.implicitHeight + 2 * Look.space.xl
    radius: Look.radiusLarge
    level: "normal"
    floating: true

    Column {
        id: column
        x: Look.space.xl
        y: Look.space.xl
        spacing: Look.space.md

        Row {
            width: tiles.implicitWidth
            spacing: Look.space.sm

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "desktop_windows"
                size: Look.icon.md
                color: Theme.primary
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - Look.icon.md - hint.width - 2 * Look.space.sm
                role: "title"
                text: "Displays"
            }
            Label {
                id: hint
                anchors.verticalCenter: parent.verticalCenter
                role: "bodySmall"
                color: Theme.outline
                text: "Super P again: next · Enter applies"
            }
        }
        Row {
            id: tiles
            spacing: Look.space.sm

            Repeater {
                model: root.options

                Rectangle {
                    id: tile
                    required property var modelData
                    required property int index
                    readonly property bool on: index === Displays.pickerIndex

                    width: Look.control.lg * 3 + Look.space.sm
                    height: width - Look.space.xs
                    radius: Look.radiusNormal
                    color: on ? Theme.primaryContainer : Theme.surfaceContainerHigh
                    border.width: on ? Look.stroke.ring : 0
                    border.color: Theme.primary

                    Label {
                        x: Look.space.md
                        y: Look.space.sm
                        role: "label"
                        color: Theme.outline
                        text: tile.index + 1
                    }
                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 2 * Look.space.md
                        spacing: Look.space.sm

                        PickerPicture {
                            anchors.horizontalCenter: parent.horizontalCenter
                            kind: tile.modelData.kind
                            only: tile.modelData.output ?? ""
                            monitors: root.monitors
                            on: tile.on
                        }
                        Label {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            role: "bodyStrong"
                            elide: Text.ElideRight
                            text: tile.modelData.title
                        }
                        Label {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            role: "caption"
                            color: Theme.outline
                            elide: Text.ElideRight
                            text: tile.modelData.sub
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Displays.pick(tile.index)
                    }
                }
            }
        }
        Item {
            width: tiles.implicitWidth
            height: Look.control.sm + Look.space.md

            Rectangle {
                width: parent.width
                height: Look.stroke.hairline
                color: Theme.outlineVariant
            }
            Button {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                kind: "tonal"
                size: "sm"
                icon: "settings"
                text: "Display settings…"
                onClicked: {
                    Displays.closePicker();
                    Settings.show("displays");
                }
            }
        }
    }
}
