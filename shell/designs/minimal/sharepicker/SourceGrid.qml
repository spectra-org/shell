pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import "../blocks"
import ".."

// A grid of SourceCards that scrolls past `rows` rows and keeps the current
// one in view (123: SP1's Windows and Workspaces).
//   items, columns, rows (shown before it scrolls), current, card
//   (a function item -> {source, glyph, appClass, title, subtitle}),
//   captures, shot, thumbHeight, empty ({glyph, title, text}: shown for no items)
//   picked(index), activated(index)
Item {
    id: root

    property var items: []
    property int columns: 3
    property int rows: 2
    property int current: -1
    property var card: item => ({})
    property bool captures: false
    property int shot: 0
    property int thumbHeight: 118
    property var empty: ({
            glyph: "visibility_off",
            title: "",
            text: ""
        })

    signal picked(int index)
    signal activated(int index)

    readonly property real cellW: (width - (columns - 1) * Look.space.md) / columns
    readonly property real cellH: thumbHeight + Look.control.lg + Look.space.md
    implicitHeight: items.length === 0 ? emptyCol.implicitHeight + 2 * Look.space.xl : Math.min(rows, Math.ceil(items.length / columns)) * (cellH + Look.space.md) - Look.space.md

    onCurrentChanged: {
        const row = Math.floor(current / columns);
        const top = row * (cellH + Look.space.md);
        if (top < flick.contentY)
            flick.contentY = top;
        else if (top + cellH > flick.contentY + flick.height)
            flick.contentY = top + cellH - flick.height;
    }

    StyledFlickable {
        id: flick
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: grid.implicitHeight
        boundsBehavior: Flickable.StopAtBounds

        Grid {
            id: grid
            width: parent.width
            columns: root.columns
            spacing: Look.space.md

            Repeater {
                model: root.items.length

                SourceCard {
                    required property int index
                    readonly property var c: root.card(root.items[index])
                    width: root.cellW
                    height: root.cellH
                    thumbHeight: root.thumbHeight
                    source: c.source ?? null
                    captures: root.captures
                    shot: root.shot
                    glyph: c.glyph ?? ""
                    mock: c.mock ?? []
                    appClass: c.appClass ?? ""
                    title: c.title ?? ""
                    subtitle: c.subtitle ?? ""
                    chosen: index === root.current
                    onClicked: root.picked(index)
                    onActivated: root.activated(index)
                }
            }
        }
    }

    Column {
        id: emptyCol
        visible: root.items.length === 0
        anchors.centerIn: parent
        width: parent.width - 2 * Look.space.xl
        spacing: Look.space.sm

        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            name: root.empty.glyph
            size: Look.icon.xl
            color: Theme.outline
        }
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            role: "bodyStrong"
            text: root.empty.title
        }
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            role: "bodySmall"
            color: Theme.onSurfaceVariant
            text: root.empty.text
        }
    }
}
