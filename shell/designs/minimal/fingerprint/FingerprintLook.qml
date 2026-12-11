pragma Singleton

import Quickshell
import QtQuick
import ".."

// Fingerprints' sizes (171 FE1 + FH1, Settings › Fingerprints), on Look's scale.
Singleton {
    // FE1's print: its width (the height is 1.2 times), the ridge's stroke
    // in the 100-unit drawing, and how long a hint tints the ridges (ms).
    readonly property int printSize: 160
    readonly property real ridge: 3.4
    readonly property int hintMs: 1500
    // Ridges without `num-enroll-stages` yet.
    readonly property int stagesUnknown: 12
    // FH1: a finger's row, its glyph tile; the confirm box;
    // the big glyph of an empty or error page; the width of running text.
    readonly property int row: 56
    readonly property int rowTile: 36
    readonly property int confirm: 360
    readonly property int big: 96
    readonly property int bigGlyph: 48
    readonly property int text: 380
    // The dim behind the confirm.
    readonly property real scrim: 0.5
}
