import QtQuick
import "../shell/designs/minimal"
import "../shell/designs/minimal/music"

// The monitor beside the game in game mode (the scene pages): the bar's
// gaming chip, the music app floating, the side panel open on the right
// edge with fake stats (FakeGamePanel), the widget dock gone or beside it.
// Gallery only.
//   dockStays: [gaming] dock = "stack"
SceneDesk {
    id: desk

    property bool dockStays: false

    modes: ["gaming"]
    dock: dockStays
    panelWidth: Look.statsWidth

    SceneWindow {
        x: desk.areaX + 60
        y: desk.areaY + 150
        width: Math.min(1060, desk.areaW - 120)
        height: 700
        active: true
        floating: true

        MusicApp {
            anchors.fill: parent
            backdrop: "transparent"
            router.stack: [
                {
                    view: "home"
                }
            ]
        }
    }

    overlay: SideDrawer {
        x: desk.width - width
        width: implicitWidth
        height: desk.height
        fullWidth: Look.statsWidth
        Component.onCompleted: _progress = 1

        FakeGamePanel {
            anchors.fill: parent
            color: "transparent"
        }
    }
}
