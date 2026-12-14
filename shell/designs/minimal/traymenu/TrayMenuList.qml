pragma ComponentBehavior: Bound

import Quickshell
import QtQuick

// A tray menu level: its entries in order. A fake menu lists fakeChildren;
// a real one opens through QsMenuOpener (only when shown).
//   tray: the BarTrayMenu
Column {
    id: level

    required property var tray
    property var handle: null
    property int depth: 0

    readonly property var fake: handle?.fakeChildren ?? null
    readonly property var entries: fake ?? opener.children?.values ?? []
    // One left column: labels line up behind an icon column when any
    // entry of this level has an icon.
    readonly property bool icons: entries.some(e => !e.isSeparator && (e.icon ?? "") !== "")
    readonly property real natural: children.reduce((m, c) => Math.max(m, c.natural ?? 0), 0)

    QsMenuOpener {
        id: opener
        menu: level.fake === null ? level.handle : null
    }

    Repeater {
        model: level.entries

        TrayMenuEntry {
            tray: level.tray
            list: level
        }
    }
}
