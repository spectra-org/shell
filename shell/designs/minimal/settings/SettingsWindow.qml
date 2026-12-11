import QtQuick
import "../../../modules/settings"
import ".."
import "../panels"

// The settings window as an app window (AppWindow): class `spectra`,
// title "Spectra Settings", floating at PanelLook.window. Esc that the
// view didn't take (a search to clear) closes it.
AppWindow {
    title: "Spectra Settings"
    open: Settings.open
    mode: "float"
    preferred: PanelLook.window
    minimum: Qt.size(720, 480)
    onCloseRequested: Settings.close()

    SettingsView {
        anchors.fill: parent
        focus: true
    }
}
