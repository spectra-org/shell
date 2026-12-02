pragma ComponentBehavior: Bound

import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/vault"
import "../shell/designs/minimal/vault/sheets"

// The save offer (115, SV1, mockup SaveLogin): a new login with one
// account, with two (work locked; once with work picked), three, the
// password update, a failed save, and long words.
Page {
    id: page

    readonly property var base: ({
            id: 1,
            kind: "save_login",
            host: "github.com",
            username: "alice-dev",
            update: "",
            item: "",
            accounts: ["personal"],
            locked: [],
            x: 0,
            y: 0,
            w: 1200,
            h: 800,
            timeout_s: 20,
            error: ""
        })
    readonly property var states: [
        {
            label: "New login, one account",
            sheet: base
        },
        {
            label: "New login, two accounts (work locked)",
            sheet: Object.assign({}, base, {
                accounts: ["personal", "work"],
                locked: ["work"]
            })
        },
        {
            label: "Two accounts, the locked one picked",
            picked: 1,
            sheet: Object.assign({}, base, {
                accounts: ["personal", "work"],
                locked: ["work"]
            })
        },
        {
            label: "Three accounts",
            sheet: Object.assign({}, base, {
                host: "auth.example.com",
                username: "alice",
                accounts: ["personal", "work", "family"],
                locked: ["family"]
            })
        },
        {
            label: "Update password (Nextcloud)",
            sheet: Object.assign({}, base, {
                host: "cloud.example.org",
                username: "alice",
                update: "personal:4f2a",
                item: "Nextcloud",
                accounts: ["personal", "work"]
            })
        },
        {
            label: "The last save failed",
            sheet: Object.assign({}, base, {
                error: "The server refused the change (409)"
            })
        },
        {
            label: "Long host and user name",
            sheet: Object.assign({}, base, {
                host: "login.microsoftonline.com",
                username: "alice.example-longname@work.example.org"
            })
        }
    ]

    Flow {
        width: 3 * (VaultLook.saveWidth + 2 * Look.space.xl) + 2 * Look.space.lg
        spacing: Look.space.lg

        Repeater {
            model: page.states

            Column {
                id: cell
                required property var modelData
                spacing: Look.space.sm

                Label {
                    role: "label"
                    text: cell.modelData.label
                }
                Rectangle {
                    width: VaultLook.saveWidth + 2 * Look.space.xl
                    height: card.implicitHeight + 2 * Look.space.xl
                    radius: Look.radiusNormal
                    color: Theme.surfaceContainerLowest

                    SaveLoginCard {
                        id: card
                        x: Look.space.xl
                        y: Look.space.xl
                        width: implicitWidth
                        height: implicitHeight
                        counting: false
                        sheet: cell.modelData.sheet
                        Component.onCompleted: picked = cell.modelData.picked ?? 0
                    }
                }
            }
        }
    }
}
