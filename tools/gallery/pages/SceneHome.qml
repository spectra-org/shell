import QtQuick
import "../shell/designs/minimal"
import "../shell/designs/minimal/home"

// The main monitor with the home overview as a window (HomeLook's window
// size), the fake house (FakeHome).
SceneDesk {
    id: desk

    dock: false

    SceneWindow {
        width: HomeLook.windowSize.w
        height: HomeLook.windowSize.h
        x: desk.areaX + (desk.areaW - width) / 2
        y: desk.areaY + (desk.areaH - height) / 2
        active: true
        floating: true

        HomeOverview {
            anchors.fill: parent
            place: "window"
            info: FakeHome.info(true)
            room: ""
        }
    }
}
