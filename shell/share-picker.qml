//@ pragma UseQApplication
// The screen-share picker (SP1): `qs -p <shell>/share-picker.qml`,
// started by spectra-share-picker when xdg-desktop-portal-hyprland asks
// what to share (its custom_picker_binary). Its own short-lived process:
// the window titles in xdph's list reach this process and its screen, never
// the shell or the daemon (009). It answers spectra-share-picker over the
// socket in SPECTRA_SHARE_PICKER_SOCKET and quits.
//@ pragma AppId spectra-share-picker
//@ pragma ShellId spectra-share-picker
import Quickshell
import QtQuick

ShellRoot {
    LazyLoader {
        active: true
        source: "designs/" + (Quickshell.env("SPECTRA_DESIGN") || "minimal") + "/SharePickerMain.qml"
    }
}
