import Quickshell
import QtQuick
import "../../modules/home"
import "home"
import "../../core"

// The home overview as an app window (`[overview] place = "window"`): a
// real toplevel in the shell's own process (AppWindow): class `spectra`,
// title "Spectra Home"; Hyprland tiles or floats it like any app
// (`[overview] window` = "float": opens floating at HomeLook.windowSize,
// remembered per monitor in home-window.json in the state dir). Closing it
// (Hyprland close, Esc on the grid, the shortcut while focused) hides it;
// it opens again as left. Lives only while the shell runs.
AppWindow {
    id: win

    title: "Spectra Home"
    open: Home.overviewOpen
    mode: Home.overviewWindow
    memory: Paths.stateDir + "/home-window.json"
    decorations: Daemon.state?.window?.decorations ?? "auto"
    escCloses: false
    preferred: Qt.size(HomeLook.windowSize.w, HomeLook.windowSize.h)
    minimum: Qt.size(720, 480)
    onCloseRequested: Home.closeOverview()

    HomeWindowContent {
        anchors.fill: parent
        focus: true
        onCloseRequested: Home.closeOverview()
    }
}
