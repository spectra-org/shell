pragma ComponentBehavior: Bound

import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/vault"
import "../shell/designs/minimal/vault/sheets"

// The PIN boxes at 4, 8, 16 and 32 typed characters, in VK1 (the unlock
// sheet) and in AF1 (the autofill bubble, locked): the field keeps its
// width, a long PIN scrolls to its newest boxes. Made-up accounts.
Page {
    id: page

    readonly property var lengths: [4, 8, 16, 32]
    readonly property var vault: ({
            accounts: [
                {
                    name: "personal",
                    email: "alice@example.org",
                    server: "vault.example.org",
                    status: "locked",
                    items: 214,
                    pin: true
                }
            ]
        })

    Column {
        spacing: Look.space.xl

        Row {
            spacing: Look.space.xl

            Repeater {
                model: page.lengths

                Column {
                    id: sheetCell
                    required property int modelData
                    spacing: Look.space.sm

                    Label {
                        role: "label"
                        text: "VK1 · " + sheetCell.modelData + " typed"
                    }
                    UnlockSheet {
                        id: sheet
                        vault: page.vault
                        sheet: ({
                                id: 1,
                                kind: "unlock",
                                account: "personal",
                                email: "alice@example.org",
                                server: "vault.example.org",
                                pin: true,
                                reason: "Spectra launcher",
                                error: ""
                            })
                        Component.onCompleted: fill("1234567890".repeat(4).slice(0, sheetCell.modelData))
                    }
                }
            }
        }
        Row {
            spacing: Look.space.xl

            Repeater {
                model: page.lengths

                Column {
                    id: bubbleCell
                    required property int modelData
                    spacing: Look.space.sm

                    Label {
                        role: "label"
                        text: "AF1 · " + bubbleCell.modelData + " typed"
                    }
                    Rectangle {
                        width: VaultLook.bubbleWidth + 2 * Look.space.xl
                        height: bubble.implicitHeight + 2 * Look.space.xl
                        radius: Look.radiusNormal
                        color: Theme.surfaceContainerLowest

                        AutofillBubble {
                            id: bubble
                            x: Look.space.xl
                            y: Look.space.xl
                            width: implicitWidth
                            height: implicitHeight
                            notchX: Look.space.xl
                            sheet: ({
                                    id: 1,
                                    kind: "autofill",
                                    app: "zen",
                                    host: "cloud.example.org",
                                    x: 0,
                                    y: 0,
                                    field: "password",
                                    locked: "personal",
                                    pin: true,
                                    choices: []
                                })
                            Component.onCompleted: fill("1234567890".repeat(4).slice(0, bubbleCell.modelData))
                        }
                    }
                }
            }
        }
    }
}
