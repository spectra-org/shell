import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/music"
import "../shell/modules/launcher"

// The hero desktop with the launcher open (`query` typed), in `look` at
// `position` (the defaults: tint, the drawer at the bottom), in `mode` with
// `results` (the wallpaper picker: mode "wallpapers", targets, target).
SceneDesk {
    id: desk

    property string look: "tint"
    property string position: "bottom"
    property string mode: "apps"
    property var results: FakeLauncher.launcherResults
    property var targets: []
    property string target: ""
    property string query: "f"

    Component.onCompleted: Launcher.query = desk.query
    Component.onDestruction: Launcher.query = ""

    SceneWindow {
        x: desk.areaX + 60
        y: desk.areaY + 120
        width: 1060
        height: 700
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

    overlay: LauncherFrame {
        anchors.fill: parent
        look: desk.look
        position: desk.position
        results: desk.results
        mode: desk.mode
        targets: desk.targets
        target: desk.target
        favourites: FakeLauncher.launcherFavourites
        reserve: desk.barReserve
        shown: true
    }
}
