pragma ComponentBehavior: Bound

import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/vault"
import "../shell/designs/minimal/vault/accounts"
import "../shell/modules/vault"

// The vault's accounts window (105 round 2 VA1, the accounts kit): the
// page with personal (unlocked, PIN on), work (locked) and old (sign-in
// needed); the locked account's detail; then the add steps: 1 the server,
// 2 sign in, 3 the second factor, 4 done. Made-up accounts.
Page {
    id: page

    readonly property var base: ({
            kind: "bitwarden",
            source: "app",
            locked: [],
            managed_by: "",
            login: "ok",
            auth: "password",
            keyring: false,
            error: null
        })
    readonly property var info: ({
            accounts: [Object.assign({}, base, {
                    name: "personal",
                    email: "alice@example.org",
                    server: "vault.example.org",
                    url: "https://vault.example.org",
                    status: "unlocked",
                    items: 214,
                    pin: true,
                    synced: Date.now() / 1000 - 120
                }), Object.assign({}, base, {
                    name: "work",
                    email: "alice@work.example.org",
                    server: "bitwarden.eu",
                    url: "https://vault.bitwarden.eu",
                    status: "locked",
                    items: 61,
                    pin: false,
                    synced: Date.now() / 1000 - 7200,
                    apps: {
                        others: false,
                        suggest: ["vesktop"],
                        apps: [
                            {
                                class: "teams-for-linux",
                                on: true,
                                fills: 4
                            },
                            {
                                class: "vesktop",
                                on: true,
                                fills: 5
                            },
                            {
                                class: "zen",
                                on: false,
                                fills: 0
                            },
                            {
                                class: "zen-work",
                                on: true,
                                fills: 12
                            }
                        ]
                    }
                }), Object.assign({}, base, {
                    name: "old",
                    email: "alice@old.example.org",
                    server: "vault.old.example.org",
                    url: "https://vault.old.example.org",
                    status: "locked",
                    items: 0,
                    pin: false,
                    synced: 0,
                    login: "needed",
                    source: "config",
                    managed_by: "vault.toml",
                    locked: ["name", "server", "email"]
                })],
            typing: false,
            signin: {
                account: "personal",
                step: "choose",
                options: ["authenticator", "email"]
            }
        })

    Component.onCompleted: VaultAccounts.fake = info
    Component.onDestruction: VaultAccounts.fake = null

    Column {
        spacing: Look.space.lg

        Label {
            role: "label"
            text: "VA1 · the vault window on Accounts: personal unlocked (PIN on), work locked, old: sign-in needed (vault.toml)"
        }
        Rectangle {
            width: VaultLook.accountsWindow.width
            height: VaultLook.accountsWindow.height
            color: Look.surfaceColor("normal")

            VaultAccountsPage {
                anchors.fill: parent
                anchors.margins: Look.space.md
                anchors.bottomMargin: 0
                selected: "personal"
            }
        }
        Row {
            spacing: Look.space.lg

            Rectangle {
                width: 600
                height: 520
                color: Look.surfaceColor("normal")

                VaultAccountsPage {
                    anchors.fill: parent
                    anchors.margins: Look.space.md
                    anchors.bottomMargin: 0
                    narrowAt: 9999
                    opened: true
                    selected: "work"
                }
            }
            Rectangle {
                width: 600
                height: 520
                color: Look.surfaceColor("normal")

                VaultAccountsPage {
                    anchors.fill: parent
                    anchors.margins: Look.space.md
                    anchors.bottomMargin: 0
                    narrowAt: 9999
                    opened: true
                    selected: "personal"
                    pinFor: "personal"
                }
            }
        }
        Label {
            role: "label"
            text: "Add · 1 server (self-hosted) · 2 sign in · 3 the second factor (choose) · 4 done"
        }
        Row {
            spacing: Look.space.lg

            Repeater {
                model: [1, 2, 3, 4]

                Surface {
                    id: pane
                    required property int modelData
                    width: 400
                    height: 460
                    level: "high"
                    bordered: false

                    VaultAccountAdd {
                        anchors.fill: parent
                        anchors.margins: Look.space.xl
                        step: pane.modelData
                        server: pane.modelData === 1 ? "self" : "bitwarden.com"
                    }
                }
            }
        }
        Label {
            role: "label"
            text: "VS1 + SG2 (114) · work: Use in apps, only zen-work and Teams (Other apps off); the suggestion for vesktop"
        }
        Rectangle {
            width: 760
            height: 1000
            color: Look.surfaceColor("normal")

            VaultAccountsPage {
                anchors.fill: parent
                anchors.margins: Look.space.md
                anchors.bottomMargin: 0
                narrowAt: 9999
                opened: true
                selected: "work"
            }
        }
    }
}
