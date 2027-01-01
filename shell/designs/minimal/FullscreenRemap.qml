import QtQuick
import Quickshell.Hyprland
import "../../modules/osd"

// Works around a Hyprland (0.57.1) quirk for Background and Bottom layers:
// a layer surface mapped while its monitor shows a fullscreen window starts
// at alpha 0 and is never faded in (onMap skips the fade-in; leaving
// fullscreen restores only Top layers). It stays invisible until it is
// mapped again. So: when `window` maps under fullscreen, remember it, and
// once that monitor leaves fullscreen unmap and map it once (`hold`). A
// layer mapped before the fullscreen is left alone (no flicker).
// The window ANDs `!hold` into its `visible`.
//   window: the PanelWindow
Item {
    id: root

    required property var window
    // True for a moment while the window is to be unmapped.
    property bool hold: false
    // Mapped under fullscreen; `pending`: mapped before Hyprland reported
    // whether it is (decided once it has).
    property bool stale: false
    property bool pending: false

    readonly property string screenName: window?.screen?.name ?? ""
    // Hyprland has reported this monitor's active workspace in full: the
    // monitor list comes first, `hasFullscreen` only with the workspace
    // list, so a bare workspace object would read "not fullscreen".
    readonly property bool known: {
        const m = Hyprland.monitors.values.find(x => x.name === screenName);
        return m?.activeWorkspace?.lastIpcObject?.hasfullscreen !== undefined;
    }
    readonly property bool fullscreen: screenName !== "" && Screens.fullscreenOn(screenName)

    // Called when the window (re)maps: on show and on a screen change.
    function mapped(): void {
        if (!window.visible || hold)
            return;
        if (!known)
            pending = true;
        else if (fullscreen)
            stale = true;
    }

    function settle(): void {
        if (pending && known) {
            pending = false;
            if (fullscreen)
                stale = true;
        }
        if (stale && known && !fullscreen) {
            stale = false;
            hold = true;
            release.restart();
        }
    }

    onKnownChanged: settle()
    onFullscreenChanged: settle()
    Component.onCompleted: mapped()

    Connections {
        target: root.window

        function onVisibleChanged() {
            if (root.window.visible) {
                root.mapped();
            } else if (!root.hold) {
                root.stale = false;
                root.pending = false;
            }
        }

        function onScreenChanged() {
            root.mapped();
        }
    }

    Timer {
        id: release
        interval: 50
        onTriggered: root.hold = false
    }
}
