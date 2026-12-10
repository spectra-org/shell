import QtQuick

// The bar's status group pills (statusGroup.js), drawn under the entries:
// one pill from a group's first entry to its last.
//   groups: [{from, to}] by entry index
//   slots:  the bar's entry Repeater (its items give the places)
Item {
    id: root

    property var groups: []
    property Repeater slots: null

    Repeater {
        model: root.groups

        Rectangle {
            required property var modelData
            readonly property Item first: root.slots?.itemAt(modelData.from) ?? null
            readonly property Item last: root.slots?.itemAt(modelData.to) ?? null
            visible: first !== null && last !== null
            x: (parent.width - width) / 2
            y: (first?.y ?? 0) - Look.barWsGap
            width: Look.barPillWidth
            height: (last?.y ?? 0) + (last?.height ?? 0) + Look.barWsGap - y
            radius: Look.radiusFull
            color: Look.surfaceColor("high")
        }
    }
}
