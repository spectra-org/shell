import QtQuick
import "blocks"
import "motion"

// A full-height panel's shape and slide on a screen edge, without the window
// (StatsPanel, HistoryPanel and the music dock are the windows). One surface
// joined to the screen edge, curving into the screen at its top and bottom like
// the bar (JoinedShape, Look.barFillet). It slides out of the edge with
// Caelestia's motion (open DefaultSpatial, close StandardSmall; no fade) and the
// content rides with the outer edge. The root is `fullWidth` plus room for the
// fillets wide; `box` is the drawn panel (input mask).
//   edge:      "right" (default)
//  "left"
//   shown:     open (animates)
//   animated:  false: open and close at once (default true)
//   fullWidth: the panel's width when open
//   level:     surface level of the fill (Look.surfaceColor, default "low")
//   (read) box: the drawn panel
//   (read) slot: where the content goes (fullWidth wide, rides the slide)
//   (read) progress: 0 closed .. 1 open (a window hides at 0)
Item {
    id: root

    property string edge: "right"
    property bool shown: false
    property bool animated: true
    property real fullWidth: Look.statsWidth
    property string level: "low"
    default property alias content: slotItem.data
    readonly property Item box: body
    readonly property Item slot: slotItem
    readonly property real progress: _progress

    readonly property real fillet: Look.barFillet
    readonly property bool atLeft: edge === "left"

    implicitWidth: fullWidth + fillet
    implicitHeight: 0

    property real _progress: 0
    onShownChanged: {
        (shown ? shrink : grow).stop();
        if (animated)
            (shown ? grow : shrink).start();
        else
            _progress = shown ? 1 : 0;
    }
    onAnimatedChanged: {
        if (!animated) {
            grow.stop();
            shrink.stop();
            _progress = shown ? 1 : 0;
        }
    }
    Component.onCompleted: {
        if (shown && animated)
            grow.start();
        else if (shown)
            _progress = 1;
    }
    SpatialAnim {
        id: grow
        target: root
        property: "_progress"
        to: 1
    }
    SmallAnim {
        id: shrink
        target: root
        property: "_progress"
        to: 0
    }

    JoinedShape {
        visible: body.width > 0
        width: root.width
        height: root.height
        bx: body.x
        by: 0
        bw: body.width
        bh: body.height
        radius: 0
        fillet: root.fillet
        color: Look.surfaceColor(root.level)
        tl: root.atLeft ? "square" : "left"
        bl: root.atLeft ? "square" : "left"
        tr: root.atLeft ? "right" : "square"
        br: root.atLeft ? "right" : "square"
    }

    // The box: the content's clip and the input region. It grows out of the
    // right edge; the content keeps to its outer (left) side.
    Item {
        id: body
        visible: width > 0
        clip: true
        width: Math.max(0, Math.min(1, root._progress)) * root.fullWidth
        height: root.height
        x: root.atLeft ? 0 : root.width - width

        Item {
            id: slotItem
            x: root.atLeft ? body.width - root.fullWidth : 0
            width: root.fullWidth
            height: body.height
        }
    }
}
