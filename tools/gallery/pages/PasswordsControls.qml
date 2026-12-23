import QtQuick

// The Passwords app on a desktop with title bars (179 WC1): no desktop
// title bar, the window's own minimize, maximize and close at the header's
// end (`galleryWindow`: what AppWindow says of its frame).
PasswordsPage {
    readonly property var galleryWindow: ({
            ownControls: true,
            frameless: true,
            maximized: false
        })

    selected: "personal:gh"
    label: "WC1 · own window buttons at the header's end, no desktop title bar"
}
