import QtQuick
import "../../../core"
import "../../../modules/stats/gameformat.js" as F
import ".."
import "../blocks"

// The frame-time graph: the worst frame per second over the
// last two minutes (oldest left), filled under the line, with the 60 fps
// (16.7 ms) line dashed. Spikes are stutter.
//   graph: per-second ms or null, oldest first
//   maxMs: the worst frame in it (sets the top, gameformat.graphTop)
Canvas {
    id: root

    property var graph: []
    property real maxMs: 0
    property color accent: Theme.primary

    readonly property real scaleTop: F.graphTop(maxMs)

    onGraphChanged: requestPaint()
    onScaleTopChanged: requestPaint()
    onAccentChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const w = width, h = height, pad = Look.stroke.ring;
        // 60 fps line.
        const y60 = pad + (1 - 16.7 / scaleTop) * (h - 2 * pad);
        ctx.strokeStyle = Theme.outlineVariant;
        ctx.lineWidth = Look.stroke.hairline;
        ctx.setLineDash([3, 4]);
        ctx.beginPath();
        ctx.moveTo(0, y60);
        ctx.lineTo(w, y60);
        ctx.stroke();
        ctx.setLineDash([]);
        const pts = F.graphPoints(graph, scaleTop);
        if (pts.length === 0)
            return;
        const px = p => p.x * w, py = p => pad + p.y * (h - 2 * pad);
        ctx.beginPath();
        ctx.moveTo(px(pts[0]), h);
        for (const p of pts)
            ctx.lineTo(px(p), py(p));
        ctx.lineTo(px(pts[pts.length - 1]), h);
        ctx.closePath();
        ctx.fillStyle = Qt.alpha(accent, Look.gameFill);
        ctx.fill();
        ctx.beginPath();
        pts.forEach((p, i) => i === 0 ? ctx.moveTo(px(p), py(p)) : ctx.lineTo(px(p), py(p)));
        ctx.strokeStyle = accent;
        ctx.lineWidth = Look.gameLine;
        ctx.lineJoin = "round";
        ctx.stroke();
    }

    Label {
        anchors.left: parent.left
        y: Math.max(0, Look.stroke.ring + (1 - 16.7 / root.scaleTop) * (root.height - 2 * Look.stroke.ring) - height - Look.space.xs)
        role: "caption"
        color: Theme.outline
        text: "16.7 ms"
    }
}
