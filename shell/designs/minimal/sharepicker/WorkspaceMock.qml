pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import "../blocks"
import ".."

// A workspace that isn't on screen, drawn from its windows (123): each
// window where it sits, its own still frame when it may be taken, else a
// quiet tile with the window glyph.
//   windows ([{x, y, w, h (fractions), source, cls}]), captures, shot
Rectangle {
    id: root

    property var windows: []
    property bool captures: false
    property int shot: 0

    color: Theme.surfaceContainerHighest

    Repeater {
        model: root.windows.length

        Thumb {
            required property int index
            // The list can change under the delegate: a missing entry draws nothing.
            readonly property var win: root.windows[index] ?? ({
                    x: 0,
                    y: 0,
                    w: 0,
                    h: 0,
                    source: null
                })
            x: Math.round(win.x * root.width) + 1
            y: Math.round(win.y * root.height) + 1
            width: Math.max(1, Math.round(win.w * root.width) - 2)
            height: Math.max(1, Math.round(win.h * root.height) - 2)
            radius: Look.space.xs
            source: win.source
            captures: root.captures
            shot: root.shot
            glyph: width >= Look.icon.xl + Look.space.sm ? "select_window" : ""
        }
    }
}
