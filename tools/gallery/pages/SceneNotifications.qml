import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/music"
import "../shell/designs/minimal/notifications"

// The main monitor (bar, no dock) with the music app floating and three
// notification popups at the top right, where PopupStack puts them.
SceneDesk {
    id: desk

    dock: false

    SceneWindow {
        x: desk.areaX + 50
        y: desk.areaY + 150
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

    overlay: PopupStackContent {
        x: desk.width - Look.spacing - width
        y: Look.spacing
        width: Look.notifWidth - 2 * Look.spacing
        popups: FakeNotifications.notifications.slice(0, 3)
    }
}
