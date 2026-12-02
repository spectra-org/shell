import QtQuick
import QtQuick.Shapes

// One concave screen corner piece (corners "all"): Look.barFillet
// square, the bar's surface colour, with a quarter circle cut out so the
// screen looks rounded there. Draws only.
//   atTop, atRight: which screen corner it sits in
Shape {
    id: root

    property bool atTop: true
    property bool atRight: true

    readonly property real f: Look.barFillet

    width: f
    height: f
    preferredRendererType: Shape.CurveRenderer

    // The corner point, its two neighbours along the edges, and the arc
    // between them (centre: the opposite corner).
    readonly property string _path: {
        const cx = atRight ? f : 0, cy = atTop ? 0 : f;
        const sweep = atTop === atRight ? 1 : 0;
        return "M " + cx + " " + cy + " L " + (f - cx) + " " + cy + " A " + f + " " + f + " 0 0 " + sweep + " " + cx + " " + (f - cy) + " Z";
    }

    ShapePath {
        fillColor: Look.surfaceColor(Look.barLevel)
        strokeWidth: -1
        PathSvg {
            path: root._path
        }
    }
}
