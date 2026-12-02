import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"

// One value of a setting as a desktop scene (the docs site's pictures, 147):
// a caption and the scene (a SceneDesk, the child), registered as the cell
// `label`. With `crop` ({x, y, w, h} of the 1920 x 1080 desktop, 16:9) only
// that part is the picture: a close-up of the bar or an edge, for pages
// rendered at GALLERY_SCALE=2 (names ending in "Close"). Gallery only.
//   label, crop
Column {
    id: root

    property string label: ""
    property var crop: null
    default property alias scene: holder.data

    readonly property real cw: crop ? crop.w : 1920
    readonly property real ch: crop ? crop.h : 1080

    spacing: Look.space.sm

    Label {
        role: "caption"
        text: root.label
    }

    Item {
        width: root.cw
        height: root.ch
        clip: true
        Component.onCompleted: Cells.add(root.label, this)

        Item {
            id: holder
            x: root.crop ? -root.crop.x : 0
            y: root.crop ? -root.crop.y : 0
            width: 1920
            height: 1080
        }
    }
}
