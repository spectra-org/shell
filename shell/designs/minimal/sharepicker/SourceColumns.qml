pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import "../../../modules/sharepicker/columns.js" as C
import "../blocks"
import ".."

// The share picker's Windows and Workspaces (138, SPM2, mockup
// SharePickerMonitors): a column per monitor, left to right as arranged and
// as wide as the monitor (at least `minColumn`), its items stacked; those on
// a special workspace (and any on no listed monitor) in a row below. A busy
// column scrolls by itself past `maxBody`; more monitors than fit at
// `minColumn` make the row scroll sideways (Shift + wheel, a touchpad swipe
// or the arrow keys).
//   layout (columns.js), items, current (index), main (the focused
//   monitor), card (item -> SourceCard fields), empty ({glyph, title, text}:
//   no items at all), emptyColumn (a column with none), captures, shot
//   picked(index), activated(index)
Item {
    id: root

    property var layout: ({
            columns: [],
            extra: [],
            extraTitle: ""
        })
    property var items: []
    property int current: -1
    property string main: ""
    property var card: item => ({})
    property var empty: ({
            glyph: "visibility_off",
            title: "",
            text: ""
        })
    property string emptyColumn: ""
    property bool captures: false
    property int shot: 0
    property int maxBody: 400
    property int minColumn: 160

    signal picked(int index)
    signal activated(int index)

    readonly property var cols: layout.columns
    readonly property var widths: C.widths(cols.map(c => c.w), width, Look.space.md, minColumn)
    readonly property real rowWidth: widths.reduce((a, b) => a + b, 0) + Math.max(0, cols.length - 1) * Look.space.md
    // Every column as tall as the tallest one's cards, at most maxBody.
    readonly property real bodyHeight: {
        let h = 0;
        cols.forEach((c, i) => {
            const n = c.items.length;
            const thumb = Math.round(C.thumbHeight(widths[i] - 2 * Look.space.sm, c.w, c.h));
            h = Math.max(h, n * (thumb + Look.control.lg + Look.space.md) + Math.max(0, n - 1) * Look.space.md);
        });
        return Math.min(maxBody, Math.max(h, Look.control.lg));
    }
    readonly property var extraItems: layout.extra.map(i => items[i])

    // The chosen column in view when the row scrolls sideways (again once
    // the sizes are known).
    function reveal(): void {
        const c = cols.findIndex(c => c.items.indexOf(current) >= 0);
        const left = c < 0 ? 0 : widths.slice(0, c).reduce((a, b) => a + b, 0) + c * Look.space.md;
        row.contentX = C.reveal(row.contentX, left, c < 0 ? 0 : widths[c], row.width, rowWidth);
    }
    onCurrentChanged: reveal()
    onRowWidthChanged: reveal()
    onWidthChanged: reveal()

    implicitHeight: items.length === 0 ? none.implicitHeight : row.height + (layout.extra.length > 0 ? Look.padding + extraHead.height + Look.space.sm + extraGrid.implicitHeight : 0)

    SourceGrid {
        id: none
        visible: root.items.length === 0
        width: parent.width
        items: []
        empty: root.empty
    }

    StyledFlickable {
        id: row
        visible: root.items.length > 0
        width: parent.width
        height: columns.implicitHeight
        clip: true
        contentWidth: root.rowWidth
        contentHeight: height
        interactive: root.rowWidth > width
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds
        wheel.sideways: true

        Row {
            id: columns
            spacing: Look.space.md

            Repeater {
                model: root.cols.length

                SourceColumn {
                    required property int index
                    readonly property var col: root.cols[index]
                    width: root.widths[index]
                    name: col.name
                    monW: col.w
                    monH: col.h
                    focused: col.name === root.main
                    indices: col.items
                    items: root.items
                    current: root.current
                    card: root.card
                    emptyText: root.emptyColumn
                    captures: root.captures
                    shot: root.shot
                    bodyHeight: root.bodyHeight
                    onPicked: i => root.picked(i)
                    onActivated: i => root.activated(i)
                }
            }
        }
    }

    Row {
        id: extraHead
        visible: root.items.length > 0 && root.layout.extra.length > 0
        y: row.height + Look.padding
        x: Look.space.xs
        width: parent.width - Look.space.xs
        spacing: Look.space.sm

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: root.layout.extraTitle === "Special" ? "star" : "help"
            size: Look.icon.sm
            color: Theme.onSurfaceVariant
        }
        Label {
            id: extraLabel
            anchors.verticalCenter: parent.verticalCenter
            role: "bodyStrong"
            text: root.layout.extraTitle
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - Look.icon.sm - extraLabel.width - 2 * Look.space.sm
            height: Look.stroke.hairline
            color: Theme.outlineVariant
        }
    }

    SourceGrid {
        id: extraGrid
        visible: extraHead.visible
        y: extraHead.y + extraHead.height + Look.space.sm
        width: parent.width
        columns: 4
        rows: 1
        thumbHeight: 86
        items: root.extraItems
        current: root.layout.extra.indexOf(root.current)
        captures: root.captures
        shot: root.shot
        card: root.card
        onPicked: i => root.picked(root.layout.extra[i])
        onActivated: i => root.activated(root.layout.extra[i])
    }
}
