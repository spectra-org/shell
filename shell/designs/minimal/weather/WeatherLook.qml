pragma Singleton

import Quickshell
import QtQuick
import ".."

// The weather widget's sizes, on Look's scale.
Singleton {
    // Weather: condition symbol size (widget), narrowest hour cell, day-name column
    // and row height in the forecast.
    readonly property int glyphWidget: 52
    readonly property int hourWidth: 52
    readonly property int dayWidth: 64
    readonly property int dayHeight: Look.icon.lg
    // Weather looks: the "hero" temperature role and glyph (wide / narrow), the
    // condition tint's strength and how far down it fades, the "curve" hours'
    // height, a range bar, a rain bar's height, the "tiles" icon circles, a day row
    // ("columns").
    readonly property string heroRole: "hero"
    readonly property int heroGlyph: 64
    readonly property int heroGlyphSmall: 52
    readonly property real tint: 0.4
    readonly property int tintHeight: 240
    readonly property int curveHeight: 64
    readonly property real curveFill: 0.22
    readonly property int range: 4
    readonly property int rainBar: 14
    // The "tiles" current tile: the condition glyph, no disc, and the condition's
    // light in the glyph's corner (its strength).
    readonly property int tileGlyph: Look.control.md

    // The card's width for `[weather.widget] size`: compact density (166
    // DS2) takes it a sixth down (the default 360 to 300, as in the mockup).
    function cardWidth(size: int): int {
        return Math.round(size * (Look.compact ? 5 / 6 : 1));
    }
    readonly property real tileGlow: 0.22
    readonly property int factIcon: Look.control.sm
    readonly property int dayRow: Look.control.sm - Look.space.xs
}
