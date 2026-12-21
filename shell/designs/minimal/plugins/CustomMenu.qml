pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../core"
import "../../../modules/plugins"
import ".."
import "../blocks"
import "../radios"

// A command module's popout (184 PG3), inside BarPopout: its glyph, text
// and tooltip on top; with a `menu`, its rows (label, sub, a radio mark
// for `checked`). A picked row spins until the module's next value; the
// popout stays open. A private module hides it all while sharing.
//   name: the module; view: its value (default: live, Plugins.module(name))
ColumnLayout {
    id: root

    property string name: ""
    property var view: Plugins.module(name)
    property int picked: -1

    readonly property bool hidden: Plugins.hides(view)
    readonly property var rows: view?.rows ?? []
    readonly property real naturalWidth: Look.barPopoutMaxWidth - 2 * Look.padding

    // The next value ends the spin.
    onViewChanged: picked = -1

    spacing: Look.space.xs

    RowLayout {
        Layout.fillWidth: true
        Layout.bottomMargin: Look.space.xs
        spacing: Look.space.md

        Icon {
            Layout.leftMargin: Look.space.xs
            name: root.view?.icon ?? "extension"
            size: Look.icon.md
            filled: true
            color: (root.view?.state ?? "") === "on" || (root.view?.state ?? "") === "busy" ? Theme.primary : Theme.onSurfaceVariant
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            Label {
                Layout.fillWidth: true
                role: "title"
                elide: Text.ElideRight
                text: root.hidden || (root.view?.text ?? "") === "" ? root.name : root.view.text
            }
            Label {
                visible: text !== ""
                Layout.fillWidth: true
                role: "caption"
                color: Theme.onSurfaceVariant
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                text: root.hidden ? "Hidden while sharing" : root.view?.tooltip ?? ""
            }
        }
    }

    SectionLabel {
        visible: root.rows.length > 0 && !root.hidden
        Layout.fillWidth: true
        text: "Choices"
    }

    Repeater {
        model: root.hidden ? [] : root.rows

        ListRow {
            id: row
            required property var modelData
            required property int index
            readonly property bool spinning: root.picked === index

            Layout.fillWidth: true
            implicitHeight: Look.control.sm + (modelData.sub !== "" ? Look.space.md : 0)
            radius: Look.radiusSmall
            Accessible.name: modelData.label
            onClicked: {
                root.picked = row.index;
                Plugins.act("pick", root.name, row.index);
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Look.space.sm
                anchors.rightMargin: Look.space.sm
                spacing: Look.space.md

                Icon {
                    id: mark
                    name: row.spinning ? "progress_activity" : row.modelData.icon !== "" ? row.modelData.icon : row.modelData.checked ? "radio_button_checked" : "radio_button_unchecked"
                    size: Look.icon.md
                    filled: row.modelData.checked
                    color: row.modelData.checked || row.spinning ? Theme.primary : Theme.onSurfaceVariant

                    RotationAnimation on rotation {
                        running: row.spinning
                        from: 0
                        to: 360
                        duration: 1000
                        loops: Animation.Infinite
                        onRunningChanged: if (!running)
                            mark.rotation = 0
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Label {
                        Layout.fillWidth: true
                        role: "body"
                        color: row.fg
                        elide: Text.ElideRight
                        text: row.modelData.label
                    }
                    Label {
                        visible: row.modelData.sub !== ""
                        Layout.fillWidth: true
                        role: "caption"
                        color: row.fgVariant
                        elide: Text.ElideRight
                        text: row.modelData.sub
                    }
                }
            }
        }
    }
}
