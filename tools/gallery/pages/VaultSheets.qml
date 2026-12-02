pragma ComponentBehavior: Bound

import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/vault"
import "../shell/designs/minimal/vault/sheets"

// The vault's sheets (105 round 2, mockup VaultSheets): VK1 unlock (the
// master password wrong once; a PIN being typed), PK1 passkey sign-in
// (a click verifies, with the fingerprint "later" option; verify =
// "always"; none found), PN1 save a passkey, WL1 which login (typing on),
// SS1 SSH confirm. Each over a scrim, as on the focused monitor. Made-up
// accounts and sites.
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
                    status: "unlocked",
                    items: 61,
                    pin: false
                }
            ],
            typing: true
        })
    readonly property var choices: [
        {
            id: "personal:1:c1",
            account: "personal",
            item: "Microsoft",
            user: "alice@example.org",
            display: "Alice"
        },
        {
            id: "work:7:c2",
            account: "work",
            item: "Microsoft 365",
            user: "alice@work.example.org",
            display: "Alice (Work)"
        }
    ]
    function login(acc, id, name, user, host, totp) {
        return {
            id: acc + ":" + id,
            account: acc,
            name: name,
            kind: "login",
            subtitle: user,
            host: host,
            has_password: true,
            has_username: true,
            has_totp: totp,
            matched: true,
            favorite: false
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
                label: "VK1 · master password, wrong once"
                UnlockSheet {
                    id: wrongSheet
                    vault: page.vault
                    usePin: false
                    sheet: ({
                            id: 1,
                            kind: "unlock",
                            account: "personal",
                            email: "alice@example.org",
                            server: "vault.example.org",
                            pin: false,
                            reason: "Spectra launcher",
                            error: "Wrong master password. Try again."
                        })
                }
            }
            Scene {
                label: "VK1 · PIN set (opens on it), three typed"
                UnlockSheet {
                    id: pinSheet
                    vault: page.vault
                    sheet: ({
                            id: 2,
                            kind: "unlock",
                            account: "work",
                            email: "alice@work.example.org",
                            server: "bitwarden.eu",
                            pin: true,
                            reason: "login.microsoft.com needs a passkey",
                            error: ""
                        })
                }
            }
            Scene {
                label: "SS1 · the SSH agent asks (22 s left)"
                SshSheet {
                    vault: page.vault
                    counting: false
                    secondsLeft: 22
                    sheet: ({
                            id: 3,
                            kind: "ssh",
                            key: "git signing key",
                            account: "personal",
                            fingerprint: "SHA256:x1Fq7cZ0yD2m8kQ3sT9vB4nH6jL1pR5wE0aU8iO9Lk",
                            program: "ssh",
                            host_key: "SHA256:4ZtQ2mN8bV6cX1zL9kJ7hG5fD3sA0pO2iU4yT6rE8aQ0",
                            timeout_s: 30
                        })
                }
            }
        }
        Row {
            spacing: Look.space.xl

            Scene {
                label: "PK1 · unlocked: a click verifies (fingerprint: a later option)"
                PasskeySheet {
                    vault: page.vault
                    later: true
                    sheet: ({
                            id: 4,
                            kind: "passkey",
                            rp: "login.microsoft.com",
                            choices: page.choices,
                            verify: false,
                            error: ""
                        })
                }
            }
            Scene {
                label: "PK1 · verify = \"always\" (PIN of the chosen account)"
                PasskeySheet {
                    vault: page.vault
                    sheet: ({
                            id: 5,
                            kind: "passkey",
                            rp: "login.microsoft.com",
                            choices: page.choices,
                            verify: true,
                            error: ""
                        })
                }
            }
            Scene {
                label: "PK1 · no matching passkey"
                PasskeySheet {
                    vault: page.vault
                    sheet: ({
                            id: 6,
                            kind: "passkey",
                            rp: "login.microsoft.com",
                            choices: [],
                            verify: false,
                            error: ""
                        })
                }
            }
        }
        Row {
            spacing: Look.space.xl

            Scene {
                label: "PN1 · save a passkey: a login per account, New login"
                PasskeySaveSheet {
                    vault: page.vault
                    sheet: ({
                            id: 7,
                            kind: "passkey_save",
                            rp: "login.microsoft.com",
                            user: "alice@example.org",
                            targets: [
                                {
                                    id: "personal:1",
                                    account: "personal",
                                    name: "Microsoft",
                                    username: "alice@example.org",
                                    has_passkey: false
                                },
                                {
                                    id: "work:7",
                                    account: "work",
                                    name: "Microsoft 365",
                                    username: "alice@work.example.org",
                                    has_passkey: true
                                }
                            ],
                            accounts: ["personal", "work"],
                            verify: false,
                            error: ""
                        })
                }
            }
            Scene {
                label: "WL1 · which login (typing on)"
                WhichLoginSheet {
                    vault: page.vault
                    sheet: ({
                            id: 8,
                            kind: "which_login",
                            app: "firefox",
                            host: "github.com",
                            password_field: true,
                            choices: [page.login("personal", "11", "GitHub", "alice", "github.com", true), page.login("work", "12", "GitHub (work)", "alice-work", "github.com", true), page.login("personal", "13", "GitHub test bot", "test-bot", "github.com", false)]
                        })
                }
            }
        }
        Row {
            spacing: Look.space.xl

            Scene {
                label: "WL1 · fallback = picker, every login (the list scrolls inside)"
                WhichLoginSheet {
                    vault: page.vault
                    current: 6
                    sheet: ({
                            id: 21,
                            kind: "which_login",
                            app: "kitty",
                            host: "",
                            password_field: false,
                            choices: ["Bank", "Cloud", "Forge", "GitHub", "Mail", "Matrix", "Shop", "Wiki"].map((n, i) => page.login(i % 2 ? "work" : "personal", String(30 + i), n, "alice", n.toLowerCase() + ".example.org", false))
                        })
                }
            }
            Scene {
                label: "Hint · the fill key with nothing to fill"
                HintSheet {
                    text: "No login field here"
                }
            }
        }
        Row {
            spacing: Look.space.xl

            Scene {
                label: "VK1 · an answer on its way (busy), no reason given"
                UnlockSheet {
                    vault: page.vault
                    busy: true
                    usePin: false
                    sheet: ({
                            id: 9,
                            kind: "unlock",
                            account: "work",
                            email: "",
                            server: "bitwarden.eu",
                            pin: false,
                            reason: "",
                            error: ""
                        })
                }
            }
            Scene {
                label: "PK1 · verify, wrong master password (work has no PIN)"
                PasskeySheet {
                    vault: page.vault
                    current: 1
                    sheet: ({
                            id: 10,
                            kind: "passkey",
                            rp: "login.microsoft.com",
                            choices: page.choices,
                            verify: true,
                            error: "Wrong master password"
                        })
                }
            }
        }
    }
    Component.onCompleted: {
        pinSheet.fill("246");
        wrongSheet.fill("correct horse");
    }
}
