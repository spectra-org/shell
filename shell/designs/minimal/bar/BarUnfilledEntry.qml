import QtQuick

// A bar entry nothing fills: no layout space; said once if it stays so,
// after the providers had time to publish.
//   entry:  the entry's id
//   lookup: the bar's BarEntryLookup
Item {
    id: root

    required property string entry
    required property var lookup
    readonly property bool empty: true

    Timer {
        interval: 5000
        running: true
        onTriggered: root.lookup.unfilled(root.entry)
    }
}
