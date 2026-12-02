import QtQuick
import "../shell/designs/minimal/music"

// The main monitor with the music app at its float size on 1920 x 1080
// (1536 x 864), on an album.
SceneDesk {
    id: desk

    dock: false

    SceneWindow {
        width: 1536
        height: 864
        x: desk.areaX + (desk.areaW - width) / 2
        y: desk.areaY + (desk.areaH - height) / 2
        active: true
        floating: true

        MusicApp {
            anchors.fill: parent
            backdrop: "transparent"
            router.stack: [
                {
                    view: "home"
                },
                {
                    view: "album",
                    id: "al-1",
                    name: "Glass Harbour",
                    crumb: "Home"
                }
            ]
        }
    }
}
