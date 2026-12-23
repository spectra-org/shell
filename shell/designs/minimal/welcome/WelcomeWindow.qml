import QtQuick
import "../../../core"
import "../../../modules/welcome"
import ".."
import "../panels"

// The welcome as an app window (AppWindow, like the settings window): class
// `spectra`, title "Spectra Welcome", floating at the card's size. An
// ordinary toplevel: moved, tiled or left for another window like any app,
// no keyboard grab, so its lines can be copied into an editor beside it.
// Shown while `wanted`; while Spectra's polkit sheet is up it is not shown
// again (the sheet keeps the keys). Closing it is Esc: for this session.
AppWindow {
    id: win

    property bool wanted: false

    open: false

    title: "Spectra Welcome"
    decorations: Daemon.state?.window?.decorations ?? "auto"
    mode: "float"
    preferred: PanelLook.card
    minimum: Qt.size(720, 480)
    escCloses: false
    onCloseRequested: Welcome.close()

    Binding {
        target: win
        property: "open"
        value: win.wanted
        when: !win.wanted || !Welcome.prompt
        restoreMode: Binding.RestoreNone
    }

    WelcomeView {
        anchors.fill: parent
        focus: true
    }
}
