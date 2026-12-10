import QtQuick
import "../../../modules/welcome"
import ".."

// The stepper as an ordinary floating window (AppWindow: class `spectra`,
// title "Spectra Welcome"), not a layer: the windows a step opens come up
// over it like over any window, and a fullscreen window covers it. While
// a step's window is out (Welcome.appOpen) it is hidden (the waiting pill
// shows instead); when it shows again it is focused on the current
// workspace (raise), also over a fullscreen window.
AppWindow {
    id: win

    title: "Spectra Welcome"
    open: Welcome.open && !Welcome.appOpen
    mode: "float"
    color: Look.surfaceColor("low")
    escCloses: false
    // The card and its margins; tall enough for the checks.
    preferred: Qt.size(35 * Look.space.lg + 2 * Look.space.xxl, Math.round(Math.min(820, (screen?.height ?? 820) * 0.9)))
    minimum: Qt.size(480, 480)
    // Closed by Hyprland: like Esc.
    onCloseRequested: Welcome.close()

    Connections {
        target: Welcome
        function onRaiseAsked(): void {
            if (win.hypr.found)
                win.hypr.raise();
        }
    }
    // Shown again (a new toplevel each time): focused even when a
    // fullscreen window is on the workspace.
    Connections {
        target: win.hypr
        function onPlaced(): void {
            Qt.callLater(() => win.hypr.raise());
        }
    }

    WelcomeView {
        anchors.fill: parent
        focus: true
    }
}
