import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/sharing"
import "../shell/modules/sharing"

// Sharing mode, this whole monitor shared (the mode switch's picture), with
// Passwords open. The page sets the state only (FakeModes.sharing); the
// indicator, the frame, the busy calendar, the hidden titles and Passwords'
// private details out are the modules' and the services' own rules.
// SceneShare and SceneShareClose build it in their own states.
SceneDesk {
    id: desk

    readonly property var galleryState: FakeModes.sharing({}, {})
    // Passwords open (off for the close-ups, where its edge would stand cut).
    property bool passwords: true

    SceneWindow {
        visible: desk.passwords
        x: desk.areaX
        y: desk.areaY
        width: desk.areaW
        height: desk.areaH
        active: true

        PasswordsPage {
            margin: 0
            winW: desk.areaW
            winH: desk.areaH
            selected: "personal:gh"
        }
    }

    overlay: [
        // Hyprland's monitor as the frame wants it (no Hyprland here).
        SharingFrames {
            anchors.fill: parent
            frames: Sharing.framesIn({
                name: "DP-1",
                id: 0,
                x: 0,
                y: 0,
                w: desk.width,
                h: desk.height,
                reserved: [desk.barReserve, 0, desk.dockReserve, 0],
                active: "2",
                special: ""
            }, [], Look.sharingFrameGap, Look.sharingFrame)
        },
        // The tab look: joined to the top edge near the right.
        SharingTabContent {
            visible: Sharing.lookOn("DP-1") === "tab"
            x: desk.width - width - Look.space.xxl
            label: "Sharing this screen"
            pulse: false
        }
    ]
}
