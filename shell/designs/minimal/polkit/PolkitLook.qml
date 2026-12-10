pragma Singleton

import QtQuick
import Quickshell
import ".."

// The polkit dialog's sizes (PA1, 172): the vault's sheet shape.
Singleton {
    readonly property int sheetWidth: 440
    readonly property real scrim: 0.55
    readonly property int tile: Look.control.lg
    readonly property int avatar: Look.control.sm
    readonly property int row: Look.control.lg
    readonly property int radio: Look.icon.sm + Look.space.xs / 2
    // The slot under the field keeps its line while empty (no jump).
    readonly property int slotMin: Look.icon.sm + Look.space.xs / 2
    readonly property string mono: "monospace"
}
