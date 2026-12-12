pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import ".."
import "../blocks"

// The frame's rail: a heading and every page as a row, fixed from the
// start. The current one tinted, done ones ticked green, skipped ones a
// dash, ones passed by themselves ticked with why ("Ethernet"). Children
// go to its foot (the welcome: Skip all and the Esc hint), `topContent` under the
// heading (the settings: its search field). Rows scroll when they don't fit.
//   icon, title: the heading
//   rows: [{id, icon, title, mark ("current"|"done"|"auto"|"skip"|""),
//          note, dot ("ok" | "error" | "off": a state dot at the end),
//          group, sub}]: a row whose `group` differs from the row
//          before starts it: its name as a heading ("": a gap); a `sub`
//          (a second line) makes it a taller row
//          an `open` row shows `detail` under it (the Loader's `row`)
//   detail: a Component shown under an open row
//   picked(id)
Rectangle {
    id: root

    property string icon: ""
    property string title: ""
    property var rows: []
    property Component detail: null
    default property alias foot: footer.data
    property alias topContent: topSlot.data

    signal picked(string id)

    color: Look.surfaceColor("low")

    // Square on the right, where it meets the page; the left corners follow
    // the card's (`radius`).
    Rectangle {
        anchors.right: parent.right
        width: root.radius
        height: parent.height
        color: root.color
    }

    Row {
        id: heading
        x: Look.space.xl
        y: Look.space.xl
        spacing: Look.space.sm

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            size: Look.icon.md
            color: Theme.primary
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            role: "title"
            text: root.title
        }
    }

    Column {
        id: topSlot
        anchors.top: heading.bottom
        anchors.topMargin: Look.space.lg
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Look.space.md
    }

    StyledFlickable {
        id: flick
        anchors.top: topSlot.bottom
        anchors.topMargin: topSlot.children.length > 0 ? Look.space.md : 0
        anchors.bottom: footer.top
        anchors.bottomMargin: Look.space.md
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Look.space.md
        anchors.rightMargin: Look.space.md
        clip: true
        contentWidth: width
        contentHeight: list.height
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: list
            width: flick.width
            spacing: Look.space.xs

            Repeater {
                model: root.rows

                Column {
                    id: entry
                    required property var modelData
                    required property int index
                    readonly property var group: modelData.group
                    // The first row of a group (none: no headings at all).
                    readonly property bool starts: group !== undefined && (index === 0 || root.rows[index - 1].group !== group)
                    width: list.width

                    Label {
                        visible: entry.starts && entry.group !== ""
                        x: Look.space.md
                        topPadding: entry.index > 0 ? Look.space.md : 0
                        bottomPadding: Look.space.xs
                        role: "caption"
                        color: Theme.outline
                        font.letterSpacing: 0.5
                        font.capitalization: Font.AllUppercase
                        text: entry.group ?? ""
                    }
                    Item {
                        visible: entry.starts && entry.group === "" && entry.index > 0
                        width: 1
                        height: Look.space.md
                    }

                    ListRow {
                        id: row
                        readonly property var modelData: entry.modelData
                        readonly property string mark: modelData.mark ?? ""
                        readonly property bool on: mark === "current"
                        readonly property bool ticked: mark === "done" || mark === "auto"
                        width: list.width
                        implicitHeight: (modelData.sub ?? "") !== "" ? Look.control.lg : PanelLook.railRow
                        radius: Look.radiusSmall
                        selected: on
                        Accessible.name: modelData.title
                        onClicked: root.picked(modelData.id)

                        Icon {
                            id: glyph
                            x: Look.space.md
                            anchors.verticalCenter: parent.verticalCenter
                            name: row.on ? row.modelData.icon : row.ticked ? "check_circle" : row.mark === "skip" ? "remove" : row.modelData.icon
                            size: Look.icon.md
                            filled: row.on
                            color: row.on ? Theme.primary : row.ticked ? Theme.green : Theme.outline
                        }
                        Column {
                            anchors.left: glyph.right
                            anchors.leftMargin: Look.space.md
                            anchors.right: note.left
                            anchors.rightMargin: Look.space.sm
                            anchors.verticalCenter: parent.verticalCenter

                            Label {
                                width: parent.width
                                role: row.on ? "bodyStrong" : "body"
                                elide: Text.ElideRight
                                color: row.on ? row.fg : row.mark === "skip" || row.mark === "auto" ? Theme.outline : Theme.onSurfaceVariant
                                text: row.modelData.title
                            }
                            Label {
                                width: parent.width
                                visible: text !== ""
                                role: "caption"
                                elide: Text.ElideRight
                                color: row.on ? row.fg : Theme.outline
                                text: row.modelData.sub ?? ""
                            }
                        }
                        // An account page's state: ok, needs you, off.
                        Rectangle {
                            id: dot
                            readonly property string kind: row.modelData.dot ?? ""
                            visible: kind !== ""
                            anchors.right: parent.right
                            anchors.rightMargin: Look.space.md
                            anchors.verticalCenter: parent.verticalCenter
                            width: Look.space.sm
                            height: width
                            radius: width / 2
                            color: kind === "error" ? Theme.error : kind === "ok" ? Theme.green : Theme.outlineVariant
                        }
                        Label {
                            id: note
                            anchors.right: dot.visible ? dot.left : parent.right
                            anchors.rightMargin: dot.visible ? Look.space.sm : Look.space.md
                            anchors.verticalCenter: parent.verticalCenter
                            role: "caption"
                            color: Theme.outline
                            text: row.modelData.note ?? ""
                        }
                    }
                    Loader {
                        readonly property var row: entry.modelData
                        width: list.width
                        active: root.detail !== null && entry.modelData.open === true
                        visible: active
                        sourceComponent: root.detail
                    }
                }
            }
        }
    }

    Column {
        id: footer
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Look.space.lg
        spacing: Look.space.sm
    }
}
