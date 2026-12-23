import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/plugins"

// A plugin's window on a desktop with title bars (179 WC1): its own
// minimize, maximize and close at the header's end (`galleryWindow`: what
// AppWindow says of its frame).
Page {
    id: page

    readonly property var galleryWindow: ({
            ownControls: true,
            frameless: true,
            maximized: false
        })

    Rectangle {
        width: 1000
        height: 400
        color: Look.surfaceColor("normal")
        Component.onCompleted: Cells.add("window", this)

        PluginWindowFrame {
            anchors.fill: parent
            name: "disk-usage"
            icon: "donut_large"
            title: "Disk usage"
        }
    }
}
