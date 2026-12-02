import QtQuick
import Quickshell
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/modules/wallpaper"

// The lock view (split: the large clock, date and password on the left,
// the weather and calendar cards in the dashboard on the right edge) on a
// 1920x1080 screen over a blurred stand-in wallpaper. It reads the Lock
// singleton (unlocked here, preview mode: no PAM) and the fake daemon
// state's lock, weather and calendar config. Media, notifications and
// battery have no data here, so they leave no room (as with the apps off).
Page {
    margin: 0

    Component.onCompleted: Wallpaper.current = {
        "DP-1": {
            path: Quickshell.shellDir + "/icons/covers/c2.png",
            fit: "cover",
            present: true
        }
    }

    LockView {
        id: view
        width: 1920
        height: 1080
        screenName: "DP-1"
        Component.onCompleted: view.showFull()
    }
}
