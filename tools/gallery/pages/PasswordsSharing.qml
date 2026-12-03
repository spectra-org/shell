import QtQuick

// The Passwords app (105 round 3): see PasswordsPage.
PasswordsPage {
    readonly property var galleryState: FakeModes.sharing({}, {})

    selected: "personal:gh"
    label: "While sharing: names only"
}
