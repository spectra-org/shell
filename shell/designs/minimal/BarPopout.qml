pragma ComponentBehavior: Bound

import QtQuick
import "../../platform"

// A bar popout's window: minimal's frame (BarPopoutBody with `content`) on
// the shared AnchoredPopout, driven by `controller` (BarPopoutState). Pinned
// (a click on the entry) it takes the keyboard (Esc closes).
//   controller: the bar's BarPopoutState
//   barWindow:  the bar's window (allowed during the focus grab)
//   atRight:    the bar is on the right edge
//   content:    the content component (sized by its implicit size)
AnchoredPopout {
    id: win

    required property var barWindow
    property Component content: null

    anchorWindow: barWindow
    // Room for the overshoot of the grow motion and the fillets.
    implicitWidth: Math.ceil(Look.barPopoutMaxWidth * 1.1) + Look.radiusNormal
    // Hyprland must not fade it over the popout's own motion: a `no_anim`
    // layer rule for spectra-bar-popout (programs.spectra.hyprland).
    namespace: "spectra-bar-popout"
    shape: body.shape
    progress: body.progress

    BarPopoutBody {
        id: body
        anchors.fill: parent
        shown: win.controller.shown
        atRight: win.atRight
        anchorY: win.controller.anchorY
        content: win.content
        pinned: win.controller.pinned
        onHoveredChanged: win.controller.setPopoutHovered(hovered)

        focus: true
        Keys.onEscapePressed: win.controller.close()
    }
}
