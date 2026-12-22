pragma ComponentBehavior: Bound

import QtQuick
import "../../../../core"
import "../../../../modules/welcome"
import "../.."
import "../../blocks"

// One declared setting, read-only (185 PZ1, PT1): its title and
// description · key, the value drawn by its type (a switch, a slider with
// its range, the choices with the current one filled, a chip per list
// item, else the value), and Copy (the option's name). A refused value
// shows in the error colour with why; the plugin got the default. An
// undeclared key: its value, "not declared".
//   row: a state.plugins.list[].settings row; plugin: whose
Item {
    id: root

    property var row: ({})
    property string plugin: ""

    readonly property string kind: row.type ?? ""
    readonly property bool bad: (row.error ?? "") !== ""
    readonly property var value: row.value
    readonly property string option: "plugins." + plugin + ".settings." + row.key

    function title(k: string): string {
        const s = String(k).replace(/_/g, " ");
        return s.charAt(0).toUpperCase() + s.slice(1);
    }
    function text(v: var): string {
        if (v === null || v === undefined)
            return "—";
        if (typeof v === "object")
            return JSON.stringify(v);
        return String(v) + (kind === "number" && row.unit ? row.unit : "");
    }
    // A list item's words: a table's first text field, else the value.
    function item(v: var): string {
        if (v !== null && typeof v === "object") {
            const k = (row.fields ?? []).find(f => typeof v[f] === "string") ?? Object.keys(v).find(f => typeof v[f] === "string");
            return k ? v[k] : JSON.stringify(v);
        }
        return String(v);
    }

    implicitHeight: Math.max(Look.control.lg, words.implicitHeight + 2 * Look.space.sm)

    Column {
        id: words
        x: Look.space.md
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, control.x - x - Look.space.md)

        Label {
            width: parent.width
            role: "body"
            elide: Text.ElideRight
            text: root.title(root.row.key ?? "")
        }
        Label {
            width: parent.width
            role: "caption"
            color: root.bad ? Theme.error : Theme.onSurfaceVariant
            elide: Text.ElideRight
            text: root.bad ? root.row.error + " · the default " + root.text(root.row.default) + " is used" : (root.kind === "" ? "not declared · " : (root.row.description ? root.row.description + " · " : "")) + root.row.key
        }
    }

    Item {
        id: control
        anchors.right: copy.left
        anchors.rightMargin: Look.space.sm
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(root.width * 0.45, shown.implicitWidth)
        height: shown.implicitHeight

        Loader {
            id: shown
            anchors.right: parent.right
            width: Math.min(root.width * 0.45, implicitWidth)
            sourceComponent: root.bad ? plain : root.kind === "bool" ? toggle : root.kind === "number" && root.row.min !== null && root.row.max !== null ? range : root.kind === "choice" ? choices : root.kind === "list" ? list : plain
        }
    }

    Component {
        id: plain
        Chip {
            kind: root.bad ? "outline" : "surface"
            icon: root.bad ? "error" : ""
            text: root.text(root.value)
        }
    }
    Component {
        id: toggle
        // Read-only: nothing answers its toggled().
        Switch {
            checked: root.value === true
            accessibleName: root.title(root.row.key)
        }
    }
    Component {
        id: range
        Row {
            spacing: Look.space.sm
            Label {
                anchors.verticalCenter: parent.verticalCenter
                role: "caption"
                color: Theme.outline
                text: root.row.min
            }
            Slider {
                anchors.verticalCenter: parent.verticalCenter
                width: 8 * Look.space.lg
                height: Look.space.md
                thickness: Look.space.sm
                orientation: Qt.Horizontal
                interactive: false
                value: (root.value - root.row.min) / Math.max(1e-9, root.row.max - root.row.min)
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                role: "caption"
                color: Theme.outline
                text: root.row.max
            }
            Chip {
                anchors.verticalCenter: parent.verticalCenter
                kind: "surface"
                text: root.text(root.value)
            }
        }
    }
    Component {
        id: choices
        Segmented {
            interactive: false
            options: (root.row.choices ?? []).map(c => ({
                        icon: "",
                        text: c
                    }))
            current: (root.row.choices ?? []).indexOf(root.value)
        }
    }
    Component {
        id: list
        Row {
            spacing: Look.space.xs
            layoutDirection: Qt.RightToLeft
            Repeater {
                model: Array.isArray(root.value) ? root.value.slice(0, 4) : []
                Chip {
                    required property var modelData
                    kind: "surface"
                    text: root.item(modelData)
                }
            }
            Chip {
                visible: Array.isArray(root.value) && root.value.length > 4
                kind: "outline"
                text: "+" + ((root.value?.length ?? 0) - 4)
            }
            Label {
                visible: Array.isArray(root.value) && root.value.length === 0
                anchors.verticalCenter: parent.verticalCenter
                role: "caption"
                color: Theme.outline
                text: "none"
            }
        }
    }

    IconButton {
        id: copy
        anchors.right: parent.right
        anchors.rightMargin: Look.space.xs
        anchors.verticalCenter: parent.verticalCenter
        kind: "plain"
        size: "sm"
        icon: "content_copy"
        accessibleName: "Copy " + root.option
        onClicked: Welcome.copy(root.option)
    }
}
