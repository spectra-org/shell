pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import "../../../modules/sharepicker/columns.js" as C
import "../blocks"
import ".."

// One monitor's column in the share picker's Windows or Workspaces (138,
// SPM2): its name and size over a rail (primary on the focused monitor),
// then its items as cards with thumbnails in the monitor's shape. Scrolls
// by itself when they are taller than `bodyHeight` and keeps the chosen one
// in view.
//   name, monW, monH, focused, indices (into items), items, current, card
//   (item -> SourceCard fields), emptyText, captures, shot, bodyHeight
//   picked(index), activated(index)
Item {
    id: root

    property string name: ""
    property int monW: 0
    property int monH: 0
    property bool focused: false
    property var indices: []
    property var items: []
    property int current: -1
    property var card: item => ({})
    property string emptyText: ""
    property bool captures: false
    property int shot: 0
    property real bodyHeight: 0

    signal picked(int index)
    signal activated(int index)

    readonly property int thumbH: Math.round(C.thumbHeight(width - 2 * Look.space.sm, monW, monH))
    readonly property real cardH: thumbH + Look.control.lg + Look.space.md

    implicitHeight: head.height + Look.space.sm + bodyHeight

    // The chosen card in view (again once the sizes are known).
    function reveal(): void {
        const r = indices.indexOf(current);
        if (r >= 0)
            body.contentY = C.reveal(body.contentY, r * (cardH + Look.space.md), cardH, body.height, cards.implicitHeight);
    }
    onCurrentChanged: reveal()
    onCardHChanged: reveal()
    onBodyHeightChanged: reveal()

    Column {
        id: head
        width: parent.width
        spacing: Look.space.xs

        Row {
            x: Look.space.xs
            width: parent.width - 2 * Look.space.xs
            spacing: Look.space.sm

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "monitor"
                size: Look.icon.sm
                color: root.focused ? Theme.primary : Theme.onSurfaceVariant
            }
            Label {
                width: parent.width - Look.icon.sm - Look.space.sm
                role: "bodyStrong"
                elide: Text.ElideRight
                color: root.focused ? Theme.primary : Theme.onSurface
                text: root.name
            }
        }
        Label {
            x: Look.space.xs
            width: parent.width - 2 * Look.space.xs
            role: "caption"
            elide: Text.ElideRight
            color: Theme.onSurfaceVariant
            text: root.monW + "×" + root.monH
        }
        Rectangle {
            width: parent.width
            height: Look.stroke.ring
            radius: height / 2
            color: root.focused ? Theme.primary : Theme.outlineVariant
        }
    }

    StyledFlickable {
        id: body
        y: head.height + Look.space.sm
        width: parent.width
        height: root.bodyHeight
        clip: true
        contentWidth: width
        contentHeight: cards.implicitHeight
        flickableDirection: Flickable.VerticalFlick
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: cards
            width: parent.width
            spacing: Look.space.md

            Repeater {
                model: root.indices.length

                SourceCard {
                    required property int index
                    readonly property int at: root.indices[index]
                    readonly property var c: root.card(root.items[at])
                    width: cards.width
                    height: root.cardH
                    thumbHeight: root.thumbH
                    source: c.source ?? null
                    captures: root.captures
                    shot: root.shot
                    glyph: c.glyph ?? ""
                    mock: c.mock ?? []
                    appClass: c.appClass ?? ""
                    title: c.title ?? ""
                    subtitle: c.subtitle ?? ""
                    chosen: at === root.current
                    onClicked: root.picked(at)
                    onActivated: root.activated(at)
                }
            }
        }
    }

    Label {
        visible: root.indices.length === 0
        y: body.y + Look.space.md
        x: Look.space.xs
        width: parent.width - 2 * Look.space.xs
        role: "bodySmall"
        wrapMode: Text.Wrap
        color: Theme.onSurfaceVariant
        text: root.emptyText
    }
}
