pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import ".."
import "../blocks"

// The "curve" hours' temperature line: a smooth curve through the hours, one point
// per slot (centred in it), filled under it, the first point (now) in the
// accent; the temperature above each point unless `labels` is off. Set
// `width`; the height is WeatherLook.curveHeight unless set.
//   temps:  numbers, one per hour (null: no point)
//   labels: the values above the points
Item {
    id: root

    property var temps: []
    property bool labels: true
    property color accent: Theme.primary

    implicitHeight: WeatherLook.curveHeight

    readonly property var points: {
        const t = temps ?? [];
        const nums = t.filter(v => typeof v === "number");
        if (nums.length === 0 || width <= 0)
            return [];
        const lo = Math.min(...nums), hi = Math.max(...nums);
        const span = Math.max(1, hi - lo);
        const top = labels ? Look.type.caption.size + 2 * Look.space.xs : Look.space.xs;
        const bottom = height - Look.space.xs;
        return t.map((v, i) => typeof v !== "number" ? null : {
                x: (i + 0.5) * width / t.length,
                y: bottom - (v - lo) / span * (bottom - top),
                v: v
            });
    }

    onPointsChanged: line.requestPaint()
    onAccentChanged: line.requestPaint()

    Canvas {
        id: line
        anchors.fill: parent

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const p = root.points.filter(q => q !== null);
            if (p.length < 2)
                return;
            const path = () => {
                ctx.moveTo(p[0].x, p[0].y);
                for (let i = 1; i < p.length; i++) {
                    const m = (p[i - 1].x + p[i].x) / 2;
                    ctx.bezierCurveTo(m, p[i - 1].y, m, p[i].y, p[i].x, p[i].y);
                }
            };
            const g = ctx.createLinearGradient(0, 0, 0, height);
            g.addColorStop(0, Qt.alpha(root.accent, WeatherLook.curveFill));
            g.addColorStop(1, Qt.alpha(root.accent, 0));
            ctx.beginPath();
            path();
            ctx.lineTo(p[p.length - 1].x, height);
            ctx.lineTo(p[0].x, height);
            ctx.closePath();
            ctx.fillStyle = g;
            ctx.fill();
            ctx.beginPath();
            path();
            ctx.strokeStyle = root.accent;
            ctx.lineWidth = Look.stroke.ring;
            ctx.stroke();
            for (let i = 0; i < p.length; i++) {
                ctx.beginPath();
                ctx.arc(p[i].x, p[i].y, i === 0 ? Look.stroke.ring * 2 : Look.stroke.ring + 0.5, 0, 2 * Math.PI);
                ctx.fillStyle = i === 0 ? root.accent : Theme.onSurface;
                ctx.fill();
            }
        }
    }

    Repeater {
        model: root.labels ? root.points : []

        Label {
            required property var modelData
            required property int index
            visible: modelData !== null
            x: (modelData?.x ?? 0) - width / 2
            y: (modelData?.y ?? 0) - height - Look.space.xs
            role: "label"
            tabular: true
            color: index === 0 ? root.accent : Theme.onSurface
            text: WeatherFormat.degrees(modelData?.v)
        }
    }
}
