pragma ComponentBehavior: Bound

import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/vault/app"
import "../shell/modules/vault"

// The Passwords app (105 round 3, PA1 + PD1) at 1600 x 960 in one state,
// with made-up items in two accounts (personal open, work locked or open).
// The Passwords* pages set it.
//   selected: the item id shown ("" none); shown: {field: value} shown;
//   edit: "" | "item" (edit `selected`) | "new"; generator: the popover open
//   category, query, workLocked, history, label (none: no caption);
//   winW, winH: the window size
Page {
    id: page

    property string selected: "personal:gh"
    property var shown: ({})
    property string edit: ""
    property bool generator: false
    property string category: "all"
    property string query: ""
    property bool workLocked: true
    // The vault service's privacy while sharing (FakeServices: the state's mode).
    readonly property bool sharing: FakeServices.vaultPrivate
    property bool history: false
    property string label: ""
    property int winW: 1600
    property int winH: 960

    readonly property var acc: ({
            kind: "bitwarden",
            source: "app",
            locked: [],
            managed_by: "",
            login: "ok",
            auth: "password",
            keyring: false,
            error: null,
            pin: true
        })
    readonly property var vault: ({
            enable: true,
            private: sharing,
            revision: 1,
            window: {
                window: "float",
                close: "hide"
            },
            accounts: [Object.assign({}, acc, {
                    name: "personal",
                    email: sharing ? "" : "alice@example.org",
                    server: "vault.example.org",
                    status: "unlocked",
                    items: 15,
                    synced: Date.now() / 1000 - 120
                }), Object.assign({}, acc, {
                    name: "work",
                    email: sharing ? "" : "alice@contoso.com",
                    server: "bitwarden.eu",
                    status: workLocked ? "locked" : "unlocked",
                    items: workLocked ? 0 : 4,
                    synced: Date.now() / 1000 - 3600
                })]
        })
    // A row as vault-service's search::row sends it: no username or host while private.
    function it(id, name, kind, sub, extra) {
        const row = Object.assign({
            id: "personal:" + id,
            account: "personal",
            name: name,
            kind: kind,
            subtitle: sub,
            host: "",
            has_password: kind === "login",
            has_username: kind === "login",
            has_totp: false,
            matched: false,
            favorite: false,
            folder: "",
            collections: [],
            deleted: false,
            passkeys: 0,
            weak: false,
            reused: false,
            revised: "2026-10-12T09:00:00Z"
        }, extra ?? {});
        return sharing ? Object.assign(row, {
            subtitle: "",
            host: ""
        }) : row;
    }
    readonly property var personal: [it("dc", "Discord", "login", "alice.dev"), it("gh", "GitHub", "login", "alice-dev", {
            host: "github.com",
            has_totp: true,
            passkeys: 1,
            favorite: true,
            folder: "personal:dev"
        }), it("hz", "Hetzner", "login", "alice@example.org", {
            has_totp: true,
            folder: "personal:dev"
        }), it("kg", "Kagi", "login", "alice@example.org"), it("nc", "Nextcloud", "login", "alice", {
            has_totp: true
        }), it("nb", "Northbank", "login", "2208 4471", {
            reused: true,
            folder: "personal:fin"
        }), it("np", "npm", "login", "alice-dev", {
            passkeys: 1,
            folder: "personal:dev"
        }), it("pm", "Proton Mail", "login", "alice@proton.me", {
            has_totp: true
        }), it("rt", "Router", "login", "admin · 192.168.1.1", {
            weak: true,
            reused: true
        }), it("sp", "Signal PIN", "note", "Secure note"), it("st", "Steam", "login", "alicegames", {
            has_totp: true
        }), it("vi", "Visa", "card", "Visa •••• 4021", {
            folder: "personal:fin"
        }), it("wp", "Wikipedia", "login", "AliceD"), it("yk", "YubiKey PIN", "note", "Secure note"), it("zu", "Zulip", "login", "alice@example.org"), it("old", "Old forum", "login", "alice", {
            deleted: true
        })]
    readonly property var work: workLocked ? [] : [Object.assign(it("fg", "Figma", "login", "alice@contoso.com"), {
            id: "work:fg",
            account: "work"
        }), Object.assign(it("ms", "Microsoft", "login", "alice@contoso.com", {
            has_totp: true,
            passkeys: 1
        }), {
            id: "work:ms",
            account: "work"
        }), Object.assign(it("bs", "build-server", "ssh_key", "ed25519"), {
            id: "work:bs",
            account: "work"
        })]
    readonly property var gh: ({
            row: personal[1],
            username: "alice-dev",
            uris: ["https://github.com", "https://gist.github.com"],
            code: {
                code: "482913",
                period: 30,
                left: 18
            },
            fingerprint: "",
            has_notes: true,
            links: [
                {
                    uri: "https://github.com",
                    match: null
                },
                {
                    uri: "https://gist.github.com",
                    match: 1
                },
                {
                    uri: "app://io.github.desktop",
                    match: null
                }
            ],
            passkeys: [
                {
                    rp_id: "github.com",
                    user_name: "alice-dev",
                    created: "2026-11-03T10:00:00Z"
                }
            ],
            folder: "Dev",
            folder_id: "personal:dev",
            collections: [],
            history: 3,
            password_changed: "2026-10-12T09:00:00Z",
            created: "2024-02-04T09:00:00Z",
            revised: "2026-10-12T09:00:00Z",
            deleted: "",
            weak: false,
            reused: false,
            editable: true,
            server: "vault.example.org"
        })
    readonly property var router: Object.assign({}, gh, {
        row: personal[8],
        username: "admin",
        links: [
            {
                uri: "http://192.168.1.1",
                match: 1
            }
        ],
        code: null,
        passkeys: [],
        folder: "",
        folder_id: "",
        history: 0,
        weak: true,
        reused: true,
        has_notes: false
    })

    Component.onCompleted: {
        const d = selected === "personal:rt" ? router : selected === "personal:gh" ? gh : null;
        Passwords.fake = {
            vault: vault,
            items: personal.concat(work),
            groups: [
                {
                    id: "personal:dev",
                    account: "personal",
                    name: "Dev",
                    kind: "folder"
                },
                {
                    id: "personal:fin",
                    account: "personal",
                    name: "Finance",
                    kind: "folder"
                },
                {
                    id: "personal:home",
                    account: "personal",
                    name: "Home",
                    kind: "folder"
                }
            ],
            selected: edit === "new" ? "" : selected,
            detail: edit === "new" ? null : (sharing && d ? Object.assign({}, d, {
                    username: "",
                    uris: [],
                    links: [],
                    passkeys: [],
                    code: null
                }) : d),
            shown: shown,
            history: history ? [
                {
                    date: "2026-10-12T09:00:00Z",
                    password: "c0rrect-Horse-7"
                },
                {
                    date: "2025-03-01T09:00:00Z",
                    password: "tr0ub4dor&3"
                }
            ] : [],
            category: category,
            query: query,
            generated: {
                value: "fjord-Ample-tulip-73-quench",
                bits: 77
            },
            draft: edit === "item" ? {
                id: "personal:gh",
                account: "personal",
                kind: "login",
                name: "GitHub",
                username: "alice-dev",
                password: "fjord-Ample-tulip-73-quench",
                totp: "otpauth://totp/GitHub:alice-dev?secret=JBSWY3DPEHPK3PXP",
                notes: "Recovery codes are in the note \"GitHub recovery\".",
                links: gh.links,
                folder: "personal:dev",
                favorite: true
            } : edit === "new" ? {
                id: "",
                account: "personal",
                kind: "login",
                name: "",
                username: "",
                password: "",
                totp: "",
                notes: "",
                links: [],
                folder: "",
                favorite: false
            } : null
        };
        if (generator)
            Qt.callLater(() => {
                const ed = page.findEditor(content);
                if (ed)
                    ed.generatorOpen = true;
            });
    }
    Component.onDestruction: Passwords.fake = null

    function findEditor(item: Item): var {
        if (item === null)
            return null;
        if (item.generatorOpen !== undefined)
            return item;
        for (let i = 0; i < item.children.length; i++) {
            const f = findEditor(item.children[i]);
            if (f)
                return f;
        }
        return null;
    }

    Column {
        spacing: Look.space.sm

        Label {
            visible: page.label !== ""
            role: "label"
            text: page.label
        }
        Rectangle {
            Component.onCompleted: if (page.label !== "")
                Cells.add(page.label, this)
            width: page.winW
            height: page.winH
            color: Look.surfaceColor("normal")

            PasswordsContent {
                id: content
                anchors.fill: parent
            }
        }
    }
}
