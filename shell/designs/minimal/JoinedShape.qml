import QtQuick
import QtQuick.Shapes

// A surface joined to screen edges (the launcher drawers; the same idea as
// the bar popout's flush shape): the rectangle bx, by, bw, bh
// with each corner one of
//   "round":  a convex corner of `radius`
//   "square": a plain corner (in a screen corner)
//   "up", "down", "left", "right": a concave fillet of `fillet` that runs
//             along the edge the body is joined to, in that direction
//             (a drawer on the bottom edge: bottom-left "left", bottom-right
//             "right"; joined to a left bar: top-left "up")
// Fillets and corners shrink with a small body, so a growing drawer stays
// clean. Draws only; the body's own Item is the input region.
//   tl, tr, br, bl: the corner kinds (top-left, top-right, ...)
//   color: the fill
Shape {
    id: root

    property real bx: 0
    property real by: 0
    property real bw: 0
    property real bh: 0
    property real radius: Look.radiusNormal
    property real fillet: Look.radiusNormal
    property color color: Look.surfaceColor(Look.barLevel)
    property string tl: "round"
    property string tr: "round"
    property string br: "round"
    property string bl: "round"

    visible: bw > 0 && bh > 0
    preferredRendererType: Shape.CurveRenderer

    // Where the path arrives at a corner, where it leaves it, and the arc
    // between (clockwise round the body: top edge left to right first).
    // sweep 1: a convex corner; 0: a concave fillet.
    function _corner(which: string, kind: string, c: real, f: real): var {
        const x0 = bx, y0 = by, x1 = bx + bw, y1 = by + bh;
        const m = {
            tl: {
                round: [[x0, y0 + c], [x0 + c, y0], c, 1],
                up: [[x0, y0 - f], [x0 + f, y0], f, 0],
                left: [[x0, y0 + f], [x0 - f, y0], f, 0],
                at: [x0, y0]
            },
            tr: {
                round: [[x1 - c, y0], [x1, y0 + c], c, 1],
                up: [[x1 - f, y0], [x1, y0 - f], f, 0],
                right: [[x1 + f, y0], [x1, y0 + f], f, 0],
                at: [x1, y0]
            },
            br: {
                round: [[x1, y1 - c], [x1 - c, y1], c, 1],
                down: [[x1, y1 + f], [x1 - f, y1], f, 0],
                right: [[x1, y1 - f], [x1 + f, y1], f, 0],
                at: [x1, y1]
            },
            bl: {
                round: [[x0 + c, y1], [x0, y1 - c], c, 1],
                down: [[x0 + f, y1], [x0, y1 + f], f, 0],
                left: [[x0 - f, y1], [x0, y1 - f], f, 0],
                at: [x0, y1]
            }
        }[which];
        const e = m[kind];
        if (!e || e[2] <= 0)
            return {
                inP: m.at,
                outP: m.at,
                r: 0,
                sweep: 1
            };
        return {
            inP: e[0],
            outP: e[1],
            r: e[2],
            sweep: e[3]
        };
    }

    readonly property string _path: {
        if (bw <= 0 || bh <= 0)
            return "";
        const c = Math.max(0, Math.min(radius, bw / 2, bh / 2));
        const f = Math.max(0, Math.min(fillet, bw / 2, bh / 2));
        const cs = [_corner("tl", tl, c, f), _corner("tr", tr, c, f), _corner("br", br, c, f), _corner("bl", bl, c, f)];
        const p = q => q[0] + " " + q[1];
        let d = "M " + p(cs[0].outP);
        for (const k of [1, 2, 3, 0]) {
            const e = cs[k];
            d += " L " + p(e.inP);
            if (e.r > 0)
                d += " A " + e.r + " " + e.r + " 0 0 " + e.sweep + " " + p(e.outP);
        }
        return d + " Z";
    }

    ShapePath {
        fillColor: root.color
        strokeWidth: -1
        PathSvg {
            path: root._path
        }
    }
}
