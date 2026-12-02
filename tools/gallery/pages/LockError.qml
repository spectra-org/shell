import QtQuick
import Quickshell
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/modules/lock"
import "../shell/modules/wallpaper"

// The Lock page with a failed attempt: the error ring and a long PAM
// lockout message, which elides to its one line under the field. The
// clock, date and field stay where they are on the Lock page.
Page {
    margin: 0

    Component.onCompleted: {
        Wallpaper.current = {
            "DP-1": {
                path: Quickshell.shellDir + "/icons/covers/c2.png",
                fit: "cover",
                present: true
            }
        };
        Lock.message = "The account is locked due to 3 failed logins. (9 minutes 58 seconds left to unlock)";
    }
    Component.onDestruction: Lock.message = ""

    LockView {
        id: view
        width: 1920
        height: 1080
        screenName: "DP-1"
        Component.onCompleted: view.showFull()
    }
}
