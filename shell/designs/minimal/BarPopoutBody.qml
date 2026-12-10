pragma ComponentBehavior: Bound

import QtQuick
import "../../core"
import "blocks"
import "motion"

// A bar popout's shape and content, without the window (BarPopout is
// the window; the gallery shows this directly). Fills the space beside the
// bar; x = 0 (atRight: x = width) is where the bar's reserved space ends.
// Flush bar: the bar's surface colour, joined to the bar edge with concave
// fillets of Look.radiusNormal. Floating bar (Look.barFloating): a rounded
// surface with the surface border; the bar window's margin is the gap.
// Grows out of the bar edge (Caelestia's DefaultSpatial), shrinks back
// with StandardSmall; switching entries moves and resizes it the same way.
//   shown:   open (animates)
//   atRight: the bar is on the right edge (the popout grows leftwards)
//   anchorY: the entry's centre: the popout centres on it, kept on screen
//   content: the content item's component (sized by its implicit height
//            and its naturalWidth, else implicitWidth)
//   minWidth, maxWidth: the width range (default Look.barPopoutMin/MaxWidth)
//   pinned:  opened by a click (BarPopoutState.pinned): a pin badge in the
//            outer padding at the top says it stays until closed
//   radius:  the outer corners (default Look.radiusNormal, as the fillets;
//            the launcher takes Look.launcherRadius)
//   (read) shape: the drawn body without fillets (the window's input mask)
//   (read) hovered: the pointer is over the shape
//   (read) progress: 0 closed .. 1 open (the window hides at 0)
Item {
    id: root

    property bool shown: false
    property bool atRight: false
    property real anchorY: height / 2
    property Component content: null
    property real minWidth: Look.barPopoutMinWidth
    property real maxWidth: Look.barPopoutMaxWidth
    property bool pinned: false
    property real radius: Look.radiusNormal
    readonly property alias shape: body
    readonly property alias hovered: hover.hovered
    readonly property alias contentItem: loader.item

    property real progress: 0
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
        property: "progress"
        to: 1
    }
    SmallAnim {
        id: shrink
        target: root
        property: "progress"
        to: 0
    }

    readonly property int r: Look.radiusNormal
    readonly property int pad: Look.padding
    readonly property bool floating: Look.barFloating
    // Full size: the content plus Look.padding; the width fits the content
    // within Look.barPopoutMinWidth..MaxWidth, the height at most the
    // screen height less the fillets (longer content scrolls).
    readonly property real fullWidth: Math.max(root.minWidth, Math.min(root.maxWidth, (loader.item?.naturalWidth ?? loader.item?.implicitWidth ?? 0) + 2 * pad))
    readonly property real naturalHeight: (loader.item?.implicitHeight ?? 0) + 2 * pad
    // Joined to the screen's top or bottom edge when centring on the
    // anchor would bring it within two fillets of that edge (a clamp would
    // leave a fillet-sized gap there): flush with the edge, its outer
    // corner a fillet along it. Flush bar only; a floating popout keeps
    // its gap. The launcher opts out with joinEdges: false.
    property bool joinEdges: true
    readonly property real _tallest: height - r
    readonly property real _centred: anchorY - Math.min(naturalHeight, _tallest) / 2
    readonly property bool atBottom: joinEdges && !floating && _centred + Math.min(naturalHeight, _tallest) > height - 2 * r
    readonly property bool atTop: joinEdges && !floating && !atBottom && _centred < 2 * r
    // Full height: the content plus Look.padding, at most the screen less
    // the fillets (one when joined to an edge); longer content scrolls.
    readonly property real fullHeight: Math.min(naturalHeight, atBottom || atTop ? _tallest : height - 2 * r)
    // Top edge: on the joined edge, else centred on the anchor and moved
    // up or down to stay on screen with room for the fillets.
    readonly property real targetY: atBottom ? height - fullHeight : atTop ? 0 : Math.max(r, Math.min(anchorY - fullHeight / 2, height - r - fullHeight))

    // Position, height and width follow switches only while open (opening starts
    // in place).
    property real bodyY: targetY
    property real bodyHeight: fullHeight
    Behavior on bodyY {
        enabled: root.progress > 0
        SpatialAnim {}
    }
    Behavior on bodyHeight {
        enabled: root.progress > 0
        SpatialAnim {}
    }
    property real openWidth: fullWidth
    Behavior on openWidth {
        enabled: root.progress > 0
        SpatialAnim {}
    }
    readonly property real bodyWidth: Math.max(0, openWidth * progress)

    // Flush: the body joined to the bar edge at x = 0 (mirrored for a right
    // bar) with fillets along it; joined to a screen edge, the corner
    // at the bar is square and the outer one a fillet along that edge.
    // Fillets and corners shrink with the body so the growing shape stays
    // clean.
    Item {
        visible: !root.floating && root.bodyWidth > 0
        width: root.width
        height: root.height
        transform: Scale {
            origin.x: root.width / 2
            xScale: root.atRight ? -1 : 1
        }

        JoinedShape {
            anchors.fill: parent
            bx: 0
            by: root.bodyY
            bw: root.bodyWidth
            bh: root.bodyHeight
            radius: root.radius
            fillet: root.r
            tl: root.atTop ? "square" : "up"
            tr: root.atTop ? "right" : "round"
            br: root.atBottom ? "right" : "round"
            bl: root.atBottom ? "square" : "down"
        }
    }

    // The body: the floating surface, the content's clip and the input
    // region.
    Item {
        id: body
        x: root.atRight ? root.width - width : 0
        y: root.bodyY
        width: root.bodyWidth
        height: root.bodyHeight
        visible: width > 0
        clip: true

        Surface {
            visible: root.floating
            anchors.fill: parent
            level: Look.barLevel
            radius: Math.min(root.radius, width / 2, height / 2)
        }

        HoverHandler {
            id: hover
        }

        // Pinned: stays when the pointer leaves (a click, Esc or a click
        // outside closes it). In the outer padding beside the content's top
        // line, so it never covers a header's own controls.
        Icon {
            x: root.atRight ? Math.max(0, Math.round((root.pad - width) / 2)) : Math.min(body.width - width, body.width - Math.round((root.pad + width) / 2))
            z: 1
            y: root.pad
            visible: root.pinned
            name: "push_pin"
            filled: true
            size: Look.icon.sm
            color: Theme.primary
            Accessible.name: "Pinned"
        }

        // Content slides out with the outer edge.
        StyledFlickable {
            x: root.atRight ? 0 : body.width - root.fullWidth
            y: 0
            width: root.fullWidth
            height: body.height
            contentWidth: width
            contentHeight: (loader.item?.implicitHeight ?? 0) + 2 * root.pad
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds

            Loader {
                id: loader
                x: root.pad
                y: root.pad
                width: root.fullWidth - 2 * root.pad
                sourceComponent: root.content
            }
        }
    }
}
