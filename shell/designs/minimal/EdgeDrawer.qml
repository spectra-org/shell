import QtQuick
import "blocks"
import "motion"

// A drawer out of a screen edge: one surface in the bar's colour joined to
// `edge` with concave fillets, outer corners `radius`. It slides out of the
// edge with Caelestia's motion (open DefaultSpatial, close StandardSmall)
// and back in; the content keeps its size and slides with the outer edge.
// With a floating bar (Look.barFloating) it floats Look.barMargin off the
// edge, rounded on all corners, and slides in whole. The root covers the
// box and its fillets: size a window to it, use `box` as its input mask.
// Children go in the box (default property), at 0,0 and boxWidth x boxHeight.
//   edge:      "right" | "left" | "top" | "bottom"
//   shown:     open (animates)
//   boxWidth, boxHeight: the open box (content plus padding)
//   radius, fillet: outer corners, concave fillets
//   (read) box: the drawn box (input mask)
//   (read) slot: where the content goes
//   (read) progress: 0 closed .. 1 open (a window hides at 0)
Item {
    id: root

    property string edge: "right"
    property bool shown: false
    property real boxWidth: 0
    property real boxHeight: 0
    property real radius: Look.osdDrawerRadius
    property real fillet: Look.osdDrawerFillet

    default property alias content: slotItem.data
    readonly property Item box: body
    // The content's parent (for an Item reparented into the drawer).
    readonly property Item slot: slotItem
    readonly property real progress: _progress

    readonly property bool side: edge === "left" || edge === "right"
    // Joined at the far end of its axis (right, bottom).
    readonly property bool far: edge === "right" || edge === "bottom"
    readonly property bool floating: Look.barFloating
    readonly property int gap: Look.barMargin

    // Room for the fillets along the edge (flush), or the gap off it
    // (floating).
    implicitWidth: side ? boxWidth + (floating ? gap : 0) : boxWidth + (floating ? 0 : 2 * fillet)
    implicitHeight: side ? boxHeight + (floating ? 0 : 2 * fillet) : boxHeight + (floating ? gap : 0)

    property real _progress: 0
    function _animate(): void {
        (shown ? shrink : grow).stop();
        (shown ? grow : shrink).start();
    }
    onShownChanged: _animate()
    Component.onCompleted: {
        if (shown)
            _animate();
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

    // Flush: the bar's surface colour, joined to the edge with fillets.
    JoinedShape {
        visible: !root.floating && body.width > 0 && body.height > 0
        width: root.width
        height: root.height
        bx: body.x
        by: body.y
        bw: body.width
        bh: body.height
        radius: root.radius
        fillet: root.fillet
        color: Look.surfaceColor(Look.barLevel)
        tl: root.edge === "right" || root.edge === "bottom" ? "round" : root.edge === "left" ? "up" : "left"
        tr: root.edge === "left" || root.edge === "bottom" ? "round" : root.edge === "right" ? "up" : "right"
        br: root.edge === "left" || root.edge === "top" ? "round" : root.edge === "right" ? "down" : "right"
        bl: root.edge === "right" || root.edge === "top" ? "round" : root.edge === "left" ? "down" : "left"
    }

    // The box: the floating surface, the content's clip and the input
    // region. Flush it grows out of its edge (depth * progress); floating it
    // keeps its size and slides in from off the edge.
    Item {
        id: body
        visible: root._progress > 0
        clip: true

        // Depth across the edge (shown part), and the floating slide.
        readonly property real depth: root.side ? root.boxWidth : root.boxHeight
        readonly property real shownDepth: root.floating ? depth : Math.max(0, depth * root._progress)
        readonly property real slide: root.floating ? (1 - root._progress) * (depth + root.gap) : 0
        // Distance of the box's joined side from the screen edge.
        readonly property real off: root.floating ? root.gap - slide : 0

        width: root.side ? shownDepth : root.boxWidth
        height: root.side ? root.boxHeight : shownDepth
        x: root.side ? (root.far ? root.width - off - width : off) : (root.floating ? 0 : root.fillet)
        y: root.side ? (root.floating ? 0 : root.fillet) : (root.far ? root.height - off - height : off)

        Surface {
            visible: root.floating
            anchors.fill: parent
            level: Look.barLevel
            radius: root.radius
            floating: true
        }

        // The content keeps to the outer edge: while opening it slides out
        // with it (flush), the part nearest the screen edge is clipped.
        Item {
            id: slotItem
            width: root.boxWidth
            height: root.boxHeight
            x: root.side && !root.far ? body.width - root.boxWidth : 0
            y: !root.side && !root.far ? body.height - root.boxHeight : 0
        }
    }
}
