pragma ComponentBehavior: Bound

import QtQuick
import ".."
import "../indicators.js" as Indicators

// A bar entry from indicator@1: empty (no layout space) until its provider
// publishes it.
//   entry:   the item's id
//   items:   the indicator@1 state shown
//   cfg:     the bar's table for the id
//   popouts: the bar's BarPopoutState
//   plain:   inside a group's pill
Item {
    id: root

    required property string entry
    required property var items
    property var cfg: null
    property var popouts: null
    property bool plain: false

    readonly property var it: Indicators.find(items, entry)
    readonly property bool empty: it === null

    implicitHeight: shown.item?.implicitHeight ?? 0

    Loader {
        id: shown
        width: parent.width
        active: root.it !== null
        sourceComponent: BarIndicator {
            item: root.it
            cfg: root.cfg
            popouts: root.popouts
            plain: root.plain
        }
    }
}
