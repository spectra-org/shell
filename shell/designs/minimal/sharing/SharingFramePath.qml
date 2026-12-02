import QtQuick
import QtQuick.Shapes
import "../../../core"
import ".."

// A frame line round a shared window, its corners shaped like
// Hyprland's: |x|^power + |y|^power = radius^power (power 2 a circle; the
// `decoration:rounding_power` squircle otherwise). Fills its parent's size;
// the line lies inside the edge.
//   radius, power: the outer corner (0: square)
//   line:          the line's width
Shape {
    id: root

    property real radius: 0
    property real power: 2
    property real line: Look.sharingFrame

    preferredRendererType: Shape.CurveRenderer

    // The line's centre path: the outer shape less half the line.
    readonly property var points: {
        const h = root.line / 2;
        const w = root.width - root.line, ht = root.height - root.line;
        const r = Math.max(0, Math.min(root.radius - h, w / 2, ht / 2));
        if (r <= 0)
            return [Qt.point(h, h), Qt.point(h + w, h), Qt.point(h + w, h + ht), Qt.point(h, h + ht), Qt.point(h, h)];
        const e = 2 / Math.max(0.5, root.power);
        const steps = 12;
        // One corner, from its horizontal edge to its vertical one.
        const corner = (cx, cy, sx, sy) => {
            const out = [];
            for (let i = 0; i <= steps; i++) {
                const t = (Math.PI / 2) * i / steps;
                const dx = Math.pow(Math.cos(t), e) * r;
                const dy = Math.pow(Math.sin(t), e) * r;
                out.push(Qt.point(cx + sx * dx, cy + sy * dy));
            }
            return out;
        };
        const tr = corner(h + w - r, h + r, 1, -1).reverse();
        const br = corner(h + w - r, h + ht - r, 1, 1);
        const bl = corner(h + r, h + ht - r, -1, 1).reverse();
        const tl = corner(h + r, h + r, -1, -1);
        const all = tr.concat(br, bl, tl);
        all.push(all[0]);
        return all;
    }

    ShapePath {
        strokeColor: Theme.error
        strokeWidth: root.line
        fillColor: "transparent"
        joinStyle: ShapePath.RoundJoin

        PathPolyline {
            path: root.points
        }
    }
}
