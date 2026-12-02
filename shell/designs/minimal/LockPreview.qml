import Quickshell
import QtQuick
import Quickshell.Wayland

// Lockscreen preview (SPECTRA_LOCK_PREVIEW): an overlay window instead of a
// session lock. Not a security boundary; Esc (in LockView) always closes it.
PanelWindow {
    id: panel

    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "spectra-lock-preview"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    // Like the lock surface: transparent only while view.seeThrough.
    color: view.seeThrough ? "transparent" : view.opaqueBase

    onVisibleChanged: {
        if (visible)
            view.forceActiveFocus();
    }

    LockView {
        id: view
        anchors.fill: parent
        screenName: panel.screen?.name ?? ""
        screen: panel.screen
    }
}
