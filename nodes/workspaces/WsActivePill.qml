pragma ComponentBehavior: Bound

import QtQuick
import Spectra.Design
import Spectra.Design.Minimal

// The active pill (after Caelestia's ActiveIndicator, see WorkspacesBar):
// its start and end edges animate on their own, the leading one first; the
// slots inside are drawn again in onPrimary.
Item {
    id: pill

    // The WorkspacesBar it draws for.
    required property Item bar

    property real start: 0
    property real end: 0
    property bool placed: false
    property real toStart: 0
    property real toEnd: 0

    readonly property var target: {
        const a = pill.bar.layout[pill.bar.activeIndex];
        return a ? {
            start: a.top,
            end: a.top + a.height
        } : null;
    }

    function slide() {
        const t = target;
        if (t === null)
            return;
        // A state push with the same layout keeps a running slide.
        if (placed && t.start === toStart && t.end === toEnd)
            return;
        toStart = t.start;
        toEnd = t.end;
        leadAnim.stop();
        trailAnim.stop();
        if (!placed) {
            start = t.start;
            end = t.end;
            placed = true;
            return;
        }
        // Moving up, the start edge leads; down, the end edge.
        const up = t.start < start;
        leadAnim.property = up ? "start" : "end";
        leadAnim.to = up ? t.start : t.end;
        trailAnim.property = up ? "end" : "start";
        trailAnim.to = up ? t.end : t.start;
        leadAnim.start();
        trailAnim.start();
    }

    onTargetChanged: slide()
    Component.onCompleted: slide()

    visible: target !== null
    y: start
    width: Look.barWsSlot
    height: Math.max(0, end - start)
    clip: true

    SpatialAnim {
        id: leadAnim
        target: pill
    }
    SpatialAnim {
        id: trailAnim
        target: pill
        duration: leadAnim.duration * Look.barWsTrail
    }

    Rectangle {
        anchors.fill: parent
        radius: Look.radiusFull
        color: pill.bar.quiet ? Look.surfaceColor("highest") : Theme.primary

        Behavior on color {
            SmallColorAnim {}
        }
    }

    WsSlots {
        bar: pill.bar
        y: -pill.start
        inverted: true
    }
}
