import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../../core"
import "../../../modules/polkit"
import ".."

// PA1 (172): the open polkit request over a scrim on the monitor that had
// the keyboard when it came; an overlay layer with exclusive keyboard, so
// no window covers it or reads the keys. A click on the scrim does nothing
// (a stray click must not cancel a pkexec); Esc and Cancel cancel.
PanelWindow {
    id: win

    screen: Quickshell.screens.find(s => s.name === Polkit.screenName) ?? Quickshell.screens[0] ?? null
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "spectra-polkit"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    color: "transparent"

    QtObject {
        id: shown
        property real value: 0
        Behavior on value {
            SmallAnim {}
        }
        Component.onCompleted: value = 1
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.surfaceContainerLowest
        opacity: PolkitLook.scrim * shown.value

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }
    }

    PolkitSheet {
        id: sheet
        anchors.centerIn: parent
        opacity: shown.value
        scale: 0.96 + 0.04 * shown.value
        flow: Polkit.flow
        detailsOpen: Polkit.details === "open"
        fingerLeftS: Polkit.fingerLeftS
        fingerTriesLeft: Polkit.fingerTriesLeft
        onSubmitted: text => Polkit.submit(text)
        onCancelled: Polkit.cancel()
        onChose: identity => Polkit.choose(identity)
    }
    Component.onCompleted: sheet.forceActiveFocus()
}
