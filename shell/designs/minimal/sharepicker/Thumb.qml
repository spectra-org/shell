import QtQuick
import Quickshell.Wayland
import Quickshell.Widgets
import "../../../core"
import "../blocks"
import ".."

// A still thumbnail of a screen or window (123): one frame when `source` is
// set and `captures` allows it (the daemon took the picker's claim), again
// whenever `shot` grows. Until then, or without a source, a quiet tile with
// `glyph` in it.
//   source:   a ShellScreen or a Wayland Toplevel (null: none)
//   captures, shot, glyph, radius
ClippingRectangle {
    id: root

    property var source: null
    property bool captures: false
    property int shot: 0
    property string glyph: ""

    color: Theme.surfaceContainerHigh

    Icon {
        anchors.centerIn: parent
        visible: !(view.item?.hasContent ?? false) && root.glyph !== ""
        name: root.glyph
        size: Look.icon.xl
        color: Theme.outline
    }

    Loader {
        id: view
        anchors.fill: parent
        active: root.captures && root.source !== null
        sourceComponent: ScreencopyView {
            captureSource: root.source
            live: false
        }
    }

    onShotChanged: {
        if (view.item && shot > 1)
            view.item.captureFrame();
    }
}
