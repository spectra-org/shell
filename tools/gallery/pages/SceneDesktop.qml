import QtQuick
import "../shell/designs/minimal/music"

// The overview's hero: the desktop (SceneDesk) with the music app as a
// small floating window, the wallpaper showing around it.
SceneDesk {
    id: desk

    SceneWindow {
        x: desk.areaX + 60
        y: desk.areaY + 120
        width: 1060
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
