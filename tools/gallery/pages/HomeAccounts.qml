import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/home"
import "../shell/modules/home"

// Home's accounts (the accounts kit): the overview window with its
// Accounts button, on the accounts page: "home", managed by home.toml,
// Sign in needed (locked fields), and "cabin" added in the app, not in
// use; then the add steps: 1 the server with a passing test, 2 the
// sign-in waiting for the browser, 2 a pasted token; the detail of the
// connected account (adopted from the config); the overview's header with
// the Accounts button. Fake house (FakeHome).
Page {
    id: page

    readonly property var accounts: [
        {
            name: "home",
            kind: "homeassistant",
            url: "https://home.example.invalid",
            host: "home.example.invalid",
            source: "config",
            locked: ["name", "kind", "url"],
            managed_by: "home.toml",
            adopted: false,
            login: "needed",
            status: "error",
            error: "needed",
            auth: "browser",
            active: true
        },
        {
            name: "cabin",
            kind: "homeassistant",
            url: "http://cabin.local:8123",
            host: "cabin.local",
            source: "app",
            locked: [],
            managed_by: "",
            adopted: false,
            login: "ok",
            status: "off",
            error: null,
            auth: "browser",
            active: false
        }
    ]
    readonly property var connected: [Object.assign({}, accounts[0], {
            login: "ok",
            status: "ok",
            error: null,
            source: "app",
            adopted: true,
            locked: [],
            managed_by: ""
        }), accounts[1]]

    function fake(list: var, extra: var): var {
        return Object.assign({}, FakeHome.info(true, {
            overview: "window"
        }), {
            accounts: list
        }, extra ?? {});
    }

    Component.onCompleted: {
        Home.fake = fake(accounts, {
            status: "no_token",
            signin: {
                account: "home",
                step: "browser",
                url: "https://home.example.invalid/auth/authorize?x",
                paste: false
            },
            check: {
                account: "home",
                step: "done",
                ok: true,
                warn: "unchecked",
                server: "Home Assistant",
                latency_ms: 38,
                problem: null
            }
        });
        Home.overviewAccounts = true;
    }
    Component.onDestruction: {
        Home.overviewAccounts = false;
        Home.fake = null;
    }

    Column {
        spacing: Look.space.lg

        Label {
            role: "label"
            text: "The overview window on Accounts · home: managed by home.toml, Sign in needed, locked · cabin: added in the app, not in use"
        }
        Rectangle {
            width: HomeLook.windowSize.w
            height: 640
            color: Look.surfaceColor("normal")

            HomeOverview {
                anchors.fill: parent
                place: "window"
            }
        }
        Label {
            role: "label"
            text: "Add · 1 server, tested · 2 browser, waiting · 2 a pasted token · the overview's header (Accounts button)"
        }
        Row {
            spacing: Look.space.lg

            Repeater {
                model: [
                    {
                        step: 1,
                        method: "browser",
                        busy: false
                    },
                    {
                        step: 2,
                        method: "browser",
                        busy: true
                    },
                    {
                        step: 2,
                        method: "token",
                        busy: false
                    }
                ]

                Surface {
                    id: pane
                    required property var modelData
                    width: 470
                    height: 470
                    level: "high"
                    bordered: false

                    HomeAccountAdd {
                        anchors.fill: parent
                        anchors.margins: Look.space.xl
                        step: pane.modelData.step
                        method: pane.modelData.method
                        busy: pane.modelData.busy
                        testedKey: pane.modelData.step === 1 ? formKey : ""
                    }
                }
            }
        }
        Row {
            spacing: Look.space.lg

            Surface {
                width: 720
                height: 420
                level: "high"
                bordered: false

                HomeAccountDetail {
                    anchors.fill: parent
                    anchors.margins: Look.space.xl
                    account: Object.assign({}, page.connected[0], {
                        enabled: true
                    })
                }
            }
            Rectangle {
                width: 560
                height: 200
                color: Look.surfaceColor("normal")

                HomeOverview {
                    anchors.fill: parent
                    place: "panel"
                    info: page.fake(page.connected)
                    room: ""
                    accounts: false
                }
            }
        }
        Label {
            role: "label"
            text: "HA1 (121) This computer · chosen here over the config's default, the list open · none set yet"
        }
        Row {
            spacing: Look.space.lg

            HomeThisComputer {
                width: 600
                open: true
                info: page.fake(page.connected, {
                    area: page.areas[1],
                    areas: page.areas,
                    area_default: "office",
                    area_chosen: true
                })
            }
            HomeThisComputer {
                width: 600
                info: page.fake(page.connected, {
                    status: "no_area",
                    area: null,
                    areas: page.areas,
                    area_default: null,
                    area_chosen: false
                })
            }
        }
    }

    readonly property var areas: [
        {
            id: "living_room",
            name: "Living room",
            icon: "mdi:sofa"
        },
        {
            id: "bedroom",
            name: "Bedroom",
            icon: "mdi:bed"
        },
        {
            id: "office",
            name: "Office",
            icon: "mdi:desk"
        },
        {
            id: "kitchen",
            name: "Kitchen",
            icon: null
        },
        {
            id: "garage",
            name: "Garage",
            icon: null
        }
    ]
}
