import QtQuick
import "../../../modules/fingerprint"
import ".."

// The fingerprint window as an app window (AppWindow): class `spectra`,
// title "Spectra Fingerprints", floating at FingerprintLook.window.
// Closing it (Hyprland close, Esc on the list, the shortcut) stops an
// enroll and releases the reader.
AppWindow {
    title: "Spectra Fingerprints"
    open: Fingerprint.open
    mode: "float"
    escCloses: false
    preferred: FingerprintLook.window
    minimum: FingerprintLook.window
    onCloseRequested: Fingerprint.close()

    FingerprintView {
        anchors.fill: parent
        focus: true
        onCloseRequested: Fingerprint.close()
    }
}
