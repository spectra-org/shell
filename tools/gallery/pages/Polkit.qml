pragma ComponentBehavior: Bound

import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/polkit"

// The polkit dialog, PA1 with FO1 (172, mockup Polkit): the password
// (enrolling a finger, typed), the finger first (pkexec; the password opens
// later), a wrong password, Details open, several identities (two admins).
// Each over a scrim, as on the focused monitor. Made-up users and commands.
Page {
    id: page

    readonly property string enrollMsg: "Privileges are required to enroll new fingerprints."
    readonly property string pkexecMsg: FakeServices.polkitMessage
    readonly property string unitMsg: "Authentication is required to restart 'tailscaled.service'."
    readonly property var alice: ({
            id: 1000,
            string: "alice",
            displayName: "Alice Example",
            isGroup: false
        })
    readonly property var bob: ({
            id: 1001,
            string: "bob",
            displayName: "Bob Example,,,",
            isGroup: false
        })

    component Scene: Rectangle {
        id: scene
        property string label: ""
        default property alias sheetSlot: slot.data
        width: slot.childrenRect.width + 2 * Look.space.xl
        height: slot.childrenRect.height + caption.height + 3 * Look.space.xl
        radius: Look.radiusNormal
        color: Qt.alpha(Theme.surfaceContainerLowest, PolkitLook.scrim)

        Label {
            id: caption
            x: Look.space.lg
            y: Look.space.md
            role: "caption"
            color: Theme.onSurfaceVariant
            text: scene.label
        }
        Item {
            id: slot
            x: Look.space.xl
            y: caption.height + 2 * Look.space.xl
            width: childrenRect.width
            height: childrenRect.height
        }
    }

    // Types into a sheet's field as a person would (the sheet keeps no
    // other way in).
    function typeInto(item: Item, text: string): void {
        if (!item)
            return;
        if (item.echoMode !== undefined && item.cursorPosition !== undefined) {
            item.text = text;
            return;
        }
        for (const c of item.children)
            page.typeInto(c, text);
    }

    Row {
        spacing: Look.space.xl

        Scene {
            label: "Password (enrolling a finger)"
            PolkitSheet {
                id: typed
                flow: FakeAuthFlow {
                    message: page.enrollMsg
                    actionId: "net.reactivated.fprint.device.enroll"
                    identities: [page.alice]
                }
                Component.onCompleted: page.typeInto(typed, "hunter2hunter")
            }
        }
        Scene {
            label: "Finger first (pkexec)"
            PolkitSheet {
                fingerLeftS: 24
                fingerTriesLeft: 3
                flow: FakeAuthFlow {
                    message: page.pkexecMsg
                    actionId: "org.freedesktop.policykit.exec"
                    isResponseRequired: false
                    inputPrompt: ""
                    supplementaryMessage: "Place your finger on the fingerprint reader"
                    identities: [page.alice]
                }
            }
        }
        Scene {
            label: "Wrong password"
            PolkitSheet {
                flow: FakeAuthFlow {
                    message: page.enrollMsg
                    actionId: "net.reactivated.fprint.device.enroll"
                    failed: true
                    identities: [page.alice]
                }
            }
        }
        Scene {
            label: "Details open"
            PolkitSheet {
                detailsOpen: true
                flow: FakeAuthFlow {
                    message: page.pkexecMsg
                    actionId: "org.freedesktop.policykit.exec"
                    identities: [page.alice]
                }
            }
        }
        Scene {
            label: "Several identities (two admins)"
            PolkitSheet {
                flow: FakeAuthFlow {
                    id: two
                    message: page.unitMsg
                    actionId: "org.freedesktop.systemd1.manage-units"
                    identities: [page.alice, page.bob]
                    selectedIdentity: page.bob
                }
            }
        }
    }
}
