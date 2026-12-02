import QtQuick
import "../../../core"
import ".."

// A small line of percentages (CPU, RAM), oldest left, filled
// under it; null samples leave a gap.
//   values: 0-100 or null, oldest first
//   size:   slots across (default History.size: the newest at the right)
Canvas {
    id: root

    property var values: []
    property int size: 60
    property color accent: Theme.primary

    implicitWidth: Look.gameSparkWidth
    implicitHeight: Look.gameSparkHeight

    onValuesChanged: requestPaint()
    onAccentChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const v = values ?? [];
        const w = width, h = height, n = Math.max(2, size);
        const x = i => (n - v.length + i) / (n - 1) * w;
        const y = p => h - Look.stroke.hairline - Math.max(0, Math.min(100, p)) / 100 * (h - 2 * Look.stroke.hairline);
        let runs = [], run = [];
        v.forEach((p, i) => {
            if (p === null || p === undefined) {
                if (run.length)
                    runs.push(run);
                run = [];
            } else {
                run.push([x(i), y(p)]);
            }
        });
        if (run.length)
            runs.push(run);
        for (const r of runs) {
            ctx.beginPath();
            ctx.moveTo(r[0][0], h);
            for (const p of r)
                ctx.lineTo(p[0], p[1]);
            ctx.lineTo(r[r.length - 1][0], h);
            ctx.closePath();
            ctx.fillStyle = Qt.alpha(accent, Look.gameFill);
            ctx.fill();
            ctx.beginPath();
            r.forEach((p, i) => i === 0 ? ctx.moveTo(p[0], p[1]) : ctx.lineTo(p[0], p[1]));
            ctx.strokeStyle = accent;
            ctx.lineWidth = Look.gameLine;
            ctx.stroke();
        }
    }
}
