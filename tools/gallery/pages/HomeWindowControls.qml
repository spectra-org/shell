import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/home"

// The home window on a desktop with title bars (179 WC1): no desktop title
// bar, the window's own buttons in a slim strip above the overview
// (`galleryWindow`: what AppWindow says of its frame).
Page {
    id: page

    readonly property var galleryWindow: ({
            ownControls: true,
            frameless: true,
            maximized: false
        })

    Rectangle {
        width: HomeLook.windowSize.w
        height: HomeLook.windowSize.h
        color: Look.surfaceColor("normal")
        Component.onCompleted: Cells.add("window", this)

        HomeWindowContent {
            anchors.fill: parent
            info: FakeHome.info(true)
        }
    }
}
