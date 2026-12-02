import Quickshell
import QtQuick
import Quickshell.Wayland

// One session-lock surface per screen. Opaque (view.opaqueBase) except
// while view.seeThrough: at the start of a lock and the end of an
// unlock to the desktop, when the live desktop shows (session_lock_xray).
WlSessionLockSurface {
    id: surface

    color: view.seeThrough ? "transparent" : view.opaqueBase

    LockView {
        id: view
        anchors.fill: parent
        screenName: surface.screen?.name ?? ""
        screen: surface.screen
    }
}
