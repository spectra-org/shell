import QtQuick
import "../../../core"
import ".."

// FE1's drawn fingerprint: `stages` ridges as open ellipse arcs, the
// first `lit` of them in `on` (from the centre out), the rest in `off`.
// Not your print (fprintd gives no image). After the mockup's print().
//   stages, lit, on, off; width (height follows, 1.2 times)
Canvas {
    id: root

    property int stages: FingerprintLook.stagesUnknown
    property int lit: 0
    property color on: Theme.primary
    property color off: Theme.surfaceContainerHighest

    implicitWidth: FingerprintLook.printSize
    implicitHeight: Math.round(width * 1.2)
    antialiasing: true

    onStagesChanged: requestPaint()
    onLitChanged: requestPaint()
    onOnChanged: requestPaint()
    onOffChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const n = Math.max(1, stages), s = width / 100;
        ctx.scale(s, s);
        ctx.lineWidth = FingerprintLook.ridge;
        ctx.lineCap = "round";
        // Inside the print's outline (the mockup clips the outer ridges).
        ctx.beginPath();
        ctx.ellipse(5, 5, 90, 114);
        ctx.clip();
        for (let i = 0; i < n; i++) {
            const t = n === 1 ? 0 : i / (n - 1);
            const rx = 5 + t * 37, ry = rx * 1.32;
            const a0 = (128 + (i % 3) * 9 - t * 14) * Math.PI / 180;
            const sweep = (292 - (i % 2) * 22 - t * 10) * Math.PI / 180;
            ctx.strokeStyle = i < lit ? on : off;
            ctx.beginPath();
            for (let k = 0; k <= 48; k++) {
                const a = a0 + sweep * k / 48;
                const x = 50 + rx * Math.cos(a), y = 66 + ry * Math.sin(a);
                if (k === 0)
                    ctx.moveTo(x, y);
                else
                    ctx.lineTo(x, y);
            }
            ctx.stroke();
        }
    }
}
