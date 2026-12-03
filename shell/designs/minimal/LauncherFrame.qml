pragma ComponentBehavior: Bound

import QtQuick
import "../../modules/launcher"
import "blocks"
import "motion"

// Where the launcher sits and how it opens, without the window
// (LauncherPanel is the window; the gallery shows this in a fake screen).
// Fills the whole screen; the bar's reserved space (`reserve`) is on the
// `atRight` side.
//   bottom, top: a drawer joined to that edge with concave fillets
//            (Look.radiusNormal), centred beside the bar
//   corner:  joined to the bar and the bottom edge (a start menu)
//   bar:     grows out of the bar at its top, joined to the top edge
//            (BarPopoutBody, as the tray popout)
//   center:  a floating card a quarter down
// The drawers slide in from their edge with Caelestia's motion (open
// DefaultSpatial, close StandardSmall), the card fades in. A floating bar
// (Look.barFloating) makes the drawers float with the bar's gap
// (Look.barMargin), rounded on all corners. The field is nearest the edge
// a drawer is joined to (bottom, corner: at the bottom), else on top.
//   position: "bottom" | "top" | "center" | "bar" | "corner"
//   atRight:  the bar is on the right edge
//   reserve:  the bar's reserved width (0: no bar on this screen)
//   shown:    open (animates)
//   results, look, favourites, mode, pendingId, leftS, fraction, targets,
//   target: passed to LauncherPanelContent
//   (read) box: the drawn box (the window's input mask)
//   (read) progress: 0 closed .. 1 open (the window hides at 0)
Item {
    id: root

    property string position: Launcher.position
    property bool atRight: false
    property real reserve: 0
    property bool shown: false
    property var results: Launcher.results
    property string look: Launcher.look
    property var favourites: Launcher.favourites
    property string mode: Launcher.mode
    property string pendingId: LauncherCommands.pendingId
    property int leftS: LauncherCommands.leftS
    property real fraction: LauncherCommands.left / LauncherCommands.countdownS
    property var targets: LauncherWallpapers.targets
    property string target: LauncherWallpapers.target

    readonly property bool inBar: position === "bar"
    readonly property bool centred: position === "center"
    readonly property bool atBottom: position === "bottom" || position === "corner"
    readonly property bool floating: Look.barFloating && !centred
    readonly property Item box: inBar ? barBody.shape : body
    readonly property real progress: inBar ? barBody.progress : _progress

    readonly property int pad: Look.padding
    readonly property int fillet: Look.radiusNormal
    readonly property int gap: Look.barMargin
    // The area beside the bar.
    readonly property real areaX: atRight ? 0 : reserve
    readonly property real areaWidth: width - reserve
    // The wallpaper mode (the picker: its strip) is wide
    // (Look.pickerMaxWidth), the rest the launcher's width.
    readonly property bool wide: mode === "wallpapers"
    property real boxWidth: Math.max(0, wide ? Math.min(Look.pickerMaxWidth, areaWidth - 2 * fillet - 2 * Look.space.xxl) : Math.min(Look.launcherWidth + 2 * pad, areaWidth - 2 * fillet))
    Behavior on boxWidth {
        enabled: root._progress > 0
        SpatialAnim {}
    }
    // Never taller than the screen: room for the fillets (and the card a
    // quarter down); the rows give way.
    readonly property real maxBoxHeight: centred ? height - Look.space.xl - centreY : height - 2 * fillet
    readonly property real centreY: Math.round(height / 4)

    property real _progress: 0
    function _animate(): void {
        (shown ? shrink : grow).stop();
        (shown ? grow : shrink).start();
    }
    onShownChanged: {
        if (!inBar)
            _animate();
    }
    Component.onCompleted: {
        if (shown && !inBar)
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

    // The box's full height (the content plus padding); follows the
    // content while open.
    readonly property real fullHeight: (loader.item?.implicitHeight ?? 0) + 2 * pad
    property real boxHeight: fullHeight
    Behavior on boxHeight {
        enabled: root._progress > 0
        SpatialAnim {}
    }

    Component {
        id: content
        LauncherPanelContent {
            results: root.results
            shown: root.shown
            look: root.look
            favourites: root.favourites
            fieldAtBottom: root.atBottom
            mode: root.mode
            pendingId: root.pendingId
            leftS: root.leftS
            fraction: root.fraction
            targets: root.targets
            target: root.target
            maxHeight: root.maxBoxHeight - 2 * root.pad
        }
    }

    // Flush drawers: the bar's surface colour, joined to the edge (and the
    // bar, for corner) with fillets.
    JoinedShape {
        visible: !root.inBar && !root.centred && !root.floating && body.height > 0
        width: root.width
        height: root.height
        bx: body.x
        by: body.y
        bw: body.width
        bh: body.height
        radius: Look.launcherRadius
        fillet: root.fillet
        color: Look.surfaceColor(Look.barLevel)
        tl: root.position === "top" ? "left" : root.position === "corner" && !root.atRight ? "up" : "round"
        tr: root.position === "top" ? "right" : root.position === "corner" && root.atRight ? "up" : "round"
        br: root.position === "top" ? "round" : root.position === "corner" && root.atRight ? "square" : "right"
        bl: root.position === "top" ? "round" : root.position === "corner" && !root.atRight ? "square" : "left"
    }

    // The box: the floating surface (card, floating drawers), the content's
    // clip and the input region. Flush drawers grow out of their edge with
    // the content sliding along; floating ones slide in whole.
    Item {
        id: body
        visible: !root.inBar && root._progress > 0
        width: root.boxWidth
        x: root.position === "corner" ? (root.atRight ? root.width - root.reserve - width : root.reserve) : root.areaX + Math.round((root.areaWidth - width) / 2)
        height: root.centred || root.floating ? root.boxHeight : Math.max(0, root.boxHeight * root._progress)
        // Floating drawers: off the edge by the gap, and slid out by
        // (1 - progress) of their height.
        readonly property real slide: (1 - root._progress) * (root.boxHeight + root.gap)
        y: {
            if (root.centred)
                return Math.max(0, Math.min(root.centreY, root.height - root.boxHeight - Look.space.xl));
            if (root.floating)
                return root.atBottom ? root.height - root.gap - height + slide : root.gap - slide;
            return root.atBottom ? root.height - height : 0;
        }
        scale: root.centred ? 0.95 + 0.05 * Math.min(1, root._progress) : 1
        clip: !root.centred

        Surface {
            visible: root.centred || root.floating
            anchors.fill: parent
            level: root.centred ? "normal" : Look.barLevel
            radius: Look.launcherRadius
            floating: true
        }

        Loader {
            id: loader
            active: !root.inBar
            sourceComponent: content
            x: root.pad
            width: root.boxWidth - 2 * root.pad
            // The content keeps to the joined edge; while opening it slides
            // with the outer edge.
            y: root.atBottom ? root.boxHeight - root.pad - height : body.height - root.boxHeight + root.pad
            height: item?.implicitHeight ?? 0
        }
    }

    // bar: out of the bar at its top, as the tray popout.
    BarPopoutBody {
        id: barBody
        visible: root.inBar
        x: root.areaX
        width: root.areaWidth
        height: root.height
        shown: root.inBar && root.shown
        atRight: root.atRight
        // At the bar's top, joined to the screen's top edge.
        anchorY: 0
        minWidth: root.boxWidth
        maxWidth: root.boxWidth
        radius: Look.launcherRadius
        content: root.inBar ? content : null
    }
}
