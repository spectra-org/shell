import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// The music library as an app window (`place = "window"`): what
// MusicWindow puts in its toplevel, at the float size (1760 × 1040 on a
// large monitor, 1536 × 864 on 1920 × 1080), and at a narrow tiled size
// (narrow layout). No real toplevel here: plain rectangles in the window colour,
// square (Hyprland draws the window's corners and border).
Page {
    Component.onCompleted: FakeMusic.use({})

    Column {
        spacing: Look.space.xl

        Label {
            role: "label"
            text: "Window · float on 1920 × 1080 (1536 × 864)"
        }
        Rectangle {
            id: big
            Component.onCompleted: Cells.add("float", this)
            width: 1536
            height: 864
            color: Look.surfaceColor("normal")
            MusicApp {
                anchors.fill: parent
                backdrop: big.color
                router.stack: [
                    {
                        view: "home"
                    }
                ]
            }
        }

        Label {
            role: "label"
            text: "Window · tiled narrow (600 × 900: MU1)"
        }
        Rectangle {
            id: narrow
            Component.onCompleted: Cells.add("narrow", this)
            width: 600
            height: 900
            color: Look.surfaceColor("normal")
            MusicApp {
                anchors.fill: parent
                backdrop: narrow.color
                router.stack: [
                    {
                        view: "albums",
                        sort: "newest"
                    }
                ]
            }
        }
    }
}
