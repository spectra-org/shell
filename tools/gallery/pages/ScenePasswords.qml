import QtQuick

// The main monitor with Passwords floating (1536 x 864): GitHub selected,
// the live code (PasswordsPage).
SceneDesk {
    id: desk

    dock: false

    SceneWindow {
        width: 1536
        height: 864
        x: desk.areaX + (desk.areaW - width) / 2
        y: desk.areaY + (desk.areaH - height) / 2
        active: true
        floating: true

        PasswordsPage {
            margin: 0
            winW: 1536
            winH: 864
            selected: "personal:gh"
        }
    }
}
