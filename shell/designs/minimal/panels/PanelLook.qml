pragma Singleton

import Quickshell
import QtQuick
import ".."

// The panel frame's fixed sizes (173 WV1): the welcome, later the settings
// window. Fixed, so nothing moves between pages; the card shrinks to fit a
// small screen, never grows with its content.
Singleton {
    // The card, and the room it keeps to the screen's edges when shrunk.
    readonly property size card: Qt.size(960, 600)
    // The settings window, where the frame is the whole window.
    readonly property size window: Qt.size(1040, 680)
    readonly property int edge: Look.space.xxl
    // The rail on the left, its rows.
    readonly property int rail: 248
    readonly property int railRow: Look.control.sm
    // The three bands: the header (title one line, text two), the action row.
    readonly property int header: 120
    readonly property int actions: 72
    // The main button's fixed slot, whatever its label; a status chip's.
    readonly property int main: 184
    readonly property int chip: 84
    // A sheet over the frame (the settings window's add / sign-in steps).
    readonly property int sheet: 520
    // The scroll indicator's width.
    readonly property int scrollBar: Look.space.xs
}
