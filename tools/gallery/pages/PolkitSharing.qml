import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/polkit"

// The polkit dialog during a screen share (172, privacy.polkit): the
// message (pkexec names the program there) and Details are hidden; the
// action id, the identity and the field stay.
Page {
    id: page

    readonly property var galleryState: FakeModes.sharing({}, {})

    Rectangle {
        width: sheet.width + 2 * Look.space.xl
        height: sheet.height + 2 * Look.space.xl
        radius: Look.radiusNormal
        color: Qt.alpha(Theme.surfaceContainerLowest, PolkitLook.scrim)

        PolkitSheet {
            id: sheet
            x: Look.space.xl
            y: Look.space.xl
            detailsOpen: true
            flow: FakeAuthFlow {
                message: FakeServices.polkitMessage
                actionId: "org.freedesktop.policykit.exec"
                identities: [
                    {
                        id: 1000,
                        string: "alice",
                        displayName: "Alice Example",
                        isGroup: false
                    }
                ]
            }
        }
    }
}
