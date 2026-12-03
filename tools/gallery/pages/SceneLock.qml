import QtQuick
import Quickshell
import "../shell/designs/minimal"
import "../shell/modules/wallpaper"

// The lock screen over the scene wallpaper: the wallpaper is drawn once,
// saved to the render's temporary runtime dir and handed to LockView as
// the monitor's picture (it blurs and dims it as on the desktop).
Item {
    id: scene

    readonly property var galleryState: FakeModes.locked()
    width: 1920
    height: 1080

    SceneWallpaper {
        id: wp
        anchors.fill: parent
    }

    LockView {
        id: view
        anchors.fill: parent
        screenName: "DP-1"
        Component.onCompleted: view.showFull()
    }

    Component.onCompleted: wp.grabToImage(r => {
        const path = (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/scene-wallpaper.png";
        r.saveToFile(path);
        Wallpaper.current = {
            "DP-1": {
                path: path,
                fit: "cover",
                present: true
            }
        };
    })
}
