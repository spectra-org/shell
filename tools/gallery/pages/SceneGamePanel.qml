import QtQuick
import "../shell/designs/minimal"
import "../shell/designs/minimal/music"

// The monitor beside the game in game mode (the scene pages): the music app
// floating; the bar's gaming chip, the side panel (fake stats) and the
// dock gone or beside it come from the state (FakeModes.gaming). Gallery only.
SceneDesk {
    id: desk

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
}
