import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../modules/lock"

// One screen's desktop shooter for the lock motion (LockShots). It lives
// in the wallpaper window, under the wallpaper image, so the copy it shows
// for a moment is never seen. While LockShots shoots (after the daemon's
// own_capture ack), it copies its screen once and hands LockShots a grab of
// it; the lock surfaces show that grab.
Item {
    id: shot

    required property var screen
    // Its window is on screen (a hidden window renders nothing to grab).
    property bool live: true
    readonly property string name: screen?.name ?? ""
    property string registered: ""

    function sync() {
        if (registered !== "" && (registered !== name || !live))
            LockShots.register(registered, false);
        registered = live ? name : "";
        if (registered !== "")
            LockShots.register(registered, true);
    }

    onNameChanged: sync()
    onLiveChanged: sync()
    Component.onCompleted: sync()
    Component.onDestruction: {
        if (registered !== "")
            LockShots.register(registered, false);
    }

    Loader {
        anchors.fill: parent
        active: LockShots.active && LockShots.claimed && shot.live && shot.screen !== null && LockShots.waitingFor.includes(shot.name)
        sourceComponent: ScreencopyView {
            captureSource: shot.screen
            live: false
            onHasContentChanged: {
                LockDebug.log(shot.name, "screen copy has content " + hasContent);
                if (hasContent)
                    grabToImage(result => LockShots.done(shot.name, result));
            }
        }
    }
}
