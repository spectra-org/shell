pragma ComponentBehavior: Bound

import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/vault"
import "../shell/designs/minimal/vault/sheets"

// The autofill bubble (105 round 3, AF1, mockup Passwords): each state
// under a made-up login field: one match, several (grouped by account,
// the key hint when set; five rows and more), the fill key's keyboard (the second row picked), the
// code step after a fill, locked (the PIN inline), a passkey for the
// site, a search pick for another host (asked first),
// and the bubble above a field at a screen's foot.
Page {
    id: page

    function row(id, name, sub, account) {
        return {
            id: id,
            account: account,
            name: name,
            kind: "login",
            subtitle: sub,
            host: "",
            has_password: true,
            has_username: true,
            has_totp: false,
            matched: true,
            favorite: false
        };
    }
    readonly property var base: ({
            id: 1,
            kind: "autofill",
            app: "zen",
            host: "cloud.example.org",
            x: 0,
            y: 0,
            w: 300,
            h: 40,
            field: "username",
            choices: [],
            code: null,
            code_item: "",
            code_id: "",
            locked: "",
            pin: false,
            passkey: "",
            keyboard: false,
            error: "",
            more: 0,
            hint: "",
            unlock: [],
            expanded: false,
            all: [],
            suggest: "",
            confirm: null
        })
    readonly property var states: [
        {
            label: "One match (cloud.example.org)",
            sheet: Object.assign({}, base, {
                choices: [row("p:1", "Nextcloud", "alice", "personal")]
            })
        },
        {
            label: "Several, the key hint (the bound fill key)",
            sheet: Object.assign({}, base, {
                hint: "SUPER SHIFT P",
                choices: [row("p:1", "Nextcloud", "alice", "personal"), row("p:2", "Nextcloud (admin)", "admin", "personal"), row("w:3", "Team cloud", "alice@contoso.com", "work")]
            })
        },
        {
            label: "Five shown, three more (no key bound)",
            sheet: Object.assign({}, base, {
                host: "auth.example.com",
                more: 3,
                choices: [row("p:1", "actual", "alice", "personal"), row("p:2", "cloud", "alice", "personal"), row("p:3", "firefly", "alice", "personal"), row("p:4", "git", "alice", "personal"), row("p:5", "immich", "alice", "personal")]
            })
        },
        {
            label: "The fill key: the keyboard, ↓ once",
            current: 1,
            sheet: Object.assign({}, base, {
                keyboard: true,
                choices: [row("p:1", "Nextcloud", "alice", "personal"), row("p:2", "Nextcloud (admin)", "admin", "personal")]
            })
        },
        {
            label: "The code step (Microsoft, just filled)",
            sheet: Object.assign({}, base, {
                app: "teams-for-linux",
                host: "login.microsoftonline.com",
                field: "code",
                code: {
                    code: "105774",
                    period: 30,
                    left: 9
                },
                code_item: "Microsoft",
                code_id: "w:ms"
            })
        },
        {
            label: "Locked: the PIN inline",
            sheet: Object.assign({}, base, {
                locked: "personal",
                pin: true,
                field: "password"
            })
        },
        {
            label: "A passkey for the site (github.com)",
            sheet: Object.assign({}, base, {
                host: "github.com",
                passkey: "alice-dev",
                choices: [row("p:gh", "GitHub", "alice-dev · password", "personal")]
            })
        },
        {
            label: "One account open, work locked (its row)",
            sheet: Object.assign({}, base, {
                choices: [row("p:1", "Nextcloud", "alice", "personal")],
                unlock: [
                    {
                        name: "work",
                        pin: true
                    }
                ]
            })
        },
        {
            label: "Other logins… opened in place (search)",
            sheet: Object.assign({}, base, {
                host: "auth.example.com",
                keyboard: true,
                expanded: true,
                choices: [row("p:1", "example.com", "alice", "personal"), row("p:2", "cloud", "alice", "personal"), row("p:3", "firefly", "alice", "personal"), row("p:4", "git", "alice", "personal"), row("p:5", "immich", "alice", "personal"), row("p:6", "vault", "admin", "personal"), row("p:7", "wiki", "alice", "personal")],
                all: [row("p:9", "Bank", "alice@bank", "personal")]
            })
        },
        {
            label: "A search pick for another host: asked first",
            sheet: Object.assign({}, base, {
                host: "auth.example.com",
                keyboard: true,
                confirm: {
                    id: "p:2",
                    name: "LDAP",
                    from: "ldap.example.com",
                    to: "auth.example.com",
                    remember: true
                }
            })
        },
        {
            label: "SG1 (114, suggest = \"bubble\"): Only work in zen-work? (once per app)",
            sheet: Object.assign({}, base, {
                app: "zen-work",
                host: "login.example.com",
                suggest: "work",
                choices: [row("w:1", "Work SSO", "bob@work.example", "work"), row("p:2", "Example", "alice", "personal")]
            })
        },
        {
            label: "Above the field (no room below)",
            up: true,
            sheet: Object.assign({}, base, {
                choices: [row("p:1", "Nextcloud", "alice", "personal")]
            })
        }
    ]

    Flow {
        width: 3 * (VaultLook.bubbleWidth + 2 * Look.space.xl) + 2 * Look.space.lg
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
                    width: VaultLook.bubbleWidth + 2 * Look.space.xl
                    height: bubble.implicitHeight + field.height + 2 * Look.space.xl + Look.space.xs
                    radius: Look.radiusNormal
                    color: Theme.surfaceContainerLowest

                    // A stand-in for the app's field.
                    Rectangle {
                        id: field
                        x: Look.space.xl
                        y: cell.modelData.up ? parent.height - height - Look.space.xl : Look.space.xl
                        width: 300
                        height: 40
                        radius: Look.radiusSmall
                        color: "transparent"
                        border.width: Look.stroke.ring
                        border.color: Theme.primary
                    }
                    AutofillBubble {
                        id: bubble
                        x: Look.space.xl
                        y: cell.modelData.up ? field.y - implicitHeight - Look.space.xs : field.y + field.height + Look.space.xs
                        width: implicitWidth
                        height: implicitHeight
                        sheet: cell.modelData.sheet
                        current: cell.modelData.current ?? 0
                        up: cell.modelData.up ?? false
                        notchX: Look.space.xl
                    }
                }
            }
        }
    }
}
