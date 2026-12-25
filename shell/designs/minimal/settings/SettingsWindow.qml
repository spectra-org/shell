import QtQuick
import "../../../core"
import "../../../modules/settings"
import ".."
import "../panels"

// The settings window as an app window (AppWindow): class `spectra`,
// title "Spectra Settings", like the apps' windows: opened the way it was
// left (settings-window.json in the state dir), first floating at
// PanelLook.window. Esc that the view didn't take (a search to clear)
// closes it.
AppWindow {
    id: win

    title: "Spectra Settings"
    open: Settings.open
    decorations: Daemon.state?.window?.decorations ?? "auto"
    mode: "float"
    memory: Paths.stateDir + "/settings-window.json"
    preferred: PanelLook.window
    minimum: Qt.size(720, 480)
    onCloseRequested: Settings.close()

    Connections {
        target: Settings

        function onWindowRaise() {
            win.hypr.raise();
        }
        function onWindowToggle() {
            if (win.hypr.focused || !win.hypr.found)
                Settings.close();
            else
                win.hypr.raise();
        }
    }

    SettingsView {
        anchors.fill: parent
        focus: true
    }
}
