pragma ComponentBehavior: Bound

import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/vault"
import "../shell/designs/minimal/vault/sheets"

// The vault's finger (decision 171, FV2 of the mockup Fingerprint): VK1
// opens on the print while the service holds a key (waiting, reading, no
// match with the tries left, a retry hint, unlocked), falls back to the PIN
// after 3 tries or with the reader busy, and says the master password is
// needed once after a restart; PK1 and PN1 with verify = "always" take a
// finger (waiting, no match, saved); the autofill bubble's inline unlock
// takes one too (waiting, no match, no key held). The finger's state is the service's (`finger`).
// Made-up accounts and sites.
Page {
    id: page

    readonly property var vault: ({
            accounts: [
                {
                    name: "personal",
                    email: "alice@example.org",
                    server: "vault.example.org",
                    status: "unlocked",
                    items: 214,
                    pin: true
                },
                {
                    name: "work",
                    email: "alice@work.example.org",
                    server: "bitwarden.eu",
                    status: "locked",
                    items: 0,
                    pin: true
                }
            ]
        })
    readonly property var choices: [
        {
            id: "personal:1:c1",
            account: "personal",
            item: "Example",
            user: "alice@example.org",
            display: "Alice"
        },
        {
            id: "work:7:c2",
            account: "work",
            item: "Example SSO",
            user: "alice@work.example.org",
            display: "Alice (Work)"
        }
    ]
    function unlock(id, finger) {
        return {
            id: id,
            kind: "unlock",
            account: "work",
            email: "alice@work.example.org",
            server: "bitwarden.eu",
            pin: true,
            reason: "Spectra launcher",
            error: "",
            finger: finger
        };
    }
    function save(id, finger) {
        return {
            id: id,
            kind: "passkey_save",
            rp: "login.example.com",
            user: "alice@example.org",
            targets: [
                {
                    id: "personal:1",
                    account: "personal",
                    name: "Example",
                    username: "alice@example.org",
                    has_passkey: false
                }
            ],
            accounts: ["personal"],
            verify: true,
            error: "",
            finger: finger
        };
    }
    function bubble(id, finger) {
        return {
            id: id,
            kind: "autofill",
            app: "zen",
            host: "cloud.example.org",
            x: 0,
            y: 0,
            w: 300,
            h: 40,
            field: "password",
            choices: [],
            code: null,
            code_item: "",
            code_id: "",
            locked: "personal",
            pin: true,
            passkey: "",
            keyboard: false,
            error: "",
            more: 0,
            hint: "",
            unlock: [],
            expanded: false,
            all: [],
            suggest: "",
            confirm: null,
            finger: finger
        };
    }
    function passkey(id, finger) {
        return {
            id: id,
            kind: "passkey",
            rp: "login.example.com",
            choices: page.choices,
            verify: true,
            error: "",
            finger: finger
        };
    }

    component Scene: Rectangle {
        id: scene
        property string label: ""
        default property alias sheetSlot: slot.data
        width: Math.max(slot.childrenRect.width, caption.implicitWidth) + 2 * Look.space.xl
        height: slot.childrenRect.height + caption.height + 3 * Look.space.xl
        radius: Look.radiusNormal
        color: Qt.alpha(Theme.surfaceContainerLowest, VaultLook.scrim)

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

    Column {
        spacing: Look.space.xl

        Row {
            spacing: Look.space.xl

            Scene {
                label: "VK1 · finger first: waiting"
                UnlockSheet {
                    vault: page.vault
                    sheet: page.unlock(1, {
                        state: "waiting",
                        tries_left: 3
                    })
                }
            }
            Scene {
                label: "reading"
                UnlockSheet {
                    vault: page.vault
                    sheet: page.unlock(2, {
                        state: "reading",
                        tries_left: 3
                    })
                }
            }
            Scene {
                label: "no match"
                UnlockSheet {
                    vault: page.vault
                    sheet: page.unlock(3, {
                        state: "no_match",
                        tries_left: 2
                    })
                }
            }
            Scene {
                label: "a retry hint"
                UnlockSheet {
                    vault: page.vault
                    sheet: page.unlock(4, {
                        state: "retry",
                        hint: "center",
                        tries_left: 3
                    })
                }
            }
            Scene {
                label: "matched: unlocked, closing"
                UnlockSheet {
                    vault: page.vault
                    sheet: page.unlock(5, {
                        state: "matched"
                    })
                }
            }
        }
        Row {
            spacing: Look.space.xl

            Scene {
                label: "VK1 · off after 3 tries: the PIN"
                UnlockSheet {
                    vault: page.vault
                    sheet: page.unlock(6, {
                        state: "off"
                    })
                }
            }
            Scene {
                label: "the reader busy"
                UnlockSheet {
                    vault: page.vault
                    sheet: page.unlock(7, {
                        state: "unavailable",
                        hint: "busy"
                    })
                }
            }
            Scene {
                label: "after a restart: no key held"
                UnlockSheet {
                    vault: page.vault
                    usePin: false
                    sheet: ({
                            id: 8,
                            kind: "unlock",
                            account: "work",
                            email: "alice@work.example.org",
                            server: "bitwarden.eu",
                            pin: false,
                            reason: "Spectra launcher",
                            error: "",
                            finger: {
                                state: "needs_unlock",
                                why: "restart",
                                max_age_h: 24
                            }
                        })
                }
            }
            Scene {
                label: "\"Use PIN\" picked, the reader still listens"
                UnlockSheet {
                    id: typed
                    vault: page.vault
                    sheet: page.unlock(9, {
                        state: "waiting",
                        tries_left: 3
                    })
                    Component.onCompleted: typed.fill("24")
                }
            }
        }
        Row {
            spacing: Look.space.xl

            Scene {
                label: "PK1 · verify = \"always\" with the finger"
                PasskeySheet {
                    vault: page.vault
                    sheet: page.passkey(10, {
                        state: "waiting",
                        tries_left: 3
                    })
                }
            }
            Scene {
                label: "PK1 · no match"
                PasskeySheet {
                    vault: page.vault
                    sheet: page.passkey(11, {
                        state: "no_match",
                        tries_left: 2
                    })
                }
            }
            Scene {
                label: "PK1 · \"Use PIN\" after 3 tries"
                PasskeySheet {
                    vault: page.vault
                    sheet: page.passkey(12, {
                        state: "off"
                    })
                }
            }
        }
        Row {
            spacing: Look.space.xl

            Scene {
                label: "PN1 · save with the finger"
                PasskeySaveSheet {
                    vault: page.vault
                    sheet: page.save(13, {
                        state: "waiting",
                        tries_left: 3
                    })
                }
            }
            Scene {
                label: "PN1 · matched: saving"
                PasskeySaveSheet {
                    vault: page.vault
                    busy: true
                    sheet: page.save(14, {
                        state: "matched"
                    })
                }
            }
        }
        Row {
            spacing: Look.space.xl

            Scene {
                label: "Bubble · inline unlock, finger first"
                AutofillBubble {
                    width: implicitWidth
                    height: implicitHeight
                    sheet: page.bubble(15, {
                        state: "waiting",
                        tries_left: 3
                    })
                }
            }
            Scene {
                label: "Bubble · no match"
                AutofillBubble {
                    width: implicitWidth
                    height: implicitHeight
                    sheet: page.bubble(16, {
                        state: "no_match",
                        tries_left: 2
                    })
                }
            }
            Scene {
                label: "Bubble · no key held: the PIN once"
                AutofillBubble {
                    width: implicitWidth
                    height: implicitHeight
                    sheet: page.bubble(17, {
                        state: "needs_unlock",
                        why: "restart",
                        max_age_h: 24
                    })
                }
            }
        }
    }
}
