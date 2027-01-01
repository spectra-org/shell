import QtQuick
import "../shell/core"
import "../shell/modules/settings"
import "../shell/modules/vault"
import "../shell/modules/music"
import "../shell/modules/home"
import "../shell/modules/nextcloud" as NC
import "../shell/modules/calendar" as Cal
import "../shell/designs/minimal"
import "../shell/designs/minimal/panels"
import "../shell/designs/minimal/settings"

// The settings window (178, SE2 + SE1's search), its content at
// PanelLook.window: the grouped rail with every page present (a reader,
// the four apps and the vault: the fake services). Wi-Fi and Bluetooth on
// the radios' fakes (Router.pinned), Fingerprints on state.fingerprint;
// the accounts pages on FakeAccounts (cards; Calendar uses the shared
// Nextcloud account: its reference row), Devices on FakeConnect ("ask": a
// tablet asks to pair, devices-off: no connect app). Opened at the state's
// page as `spectra settings <page>` would; the search states type into the
// field (state.settings_window.config: what the config sets, for the read-only
// rows).
//   (states) wifi, wifi-off, wifi-sharing (names hidden, a wrong password
//   asked again), bluetooth, bluetooth-pair, bluetooth-sharing (names hidden,
//   a code to compare), fingerprints,
//   fingerprints-add, fingerprints-scan, nextcloud, nextcloud-signout (what
//   each app loses), calendar, calendar-rejected (the shared password: both
//   dots red, Fix in Nextcloud), calendar-unused (the switch off),
//   calendar-sharing, music, music-rejected, music-add (the add sheet),
//   music-sharing, home, home-empty, vault, devices, devices-off, no-reader (fprintd
//   sees no reader: no Fingerprints row), search
//   ("pixel": pages, items, options), search-sharing (the items hidden),
//   search-device (a config hit opened: Devices with the row tinted),
//   plugins (184: running, stopped with its log, not loaded; the rail's dot),
//   plugins-sharing (the private module's command and log hidden),
//   search-hit (a hit no page shows: its row in place under it), no-match (FingerprintEnroll: every state of the Fingerprints page)
Page {
    id: page

    margin: 0

    readonly property real dec9: new Date(2026, 11, 9).getTime() / 1000
    readonly property var fingers: ({
            enable: true,
            open: 0,
            open_finger: null,
            rev: 1,
            reader: "ready",
            device: "Synaptics 06cb:00bd",
            scan_type: "press",
            fingers: [
                {
                    finger: "right-index-finger",
                    added: dec9
                },
                {
                    finger: "left-index-finger",
                    added: dec9 + 86400
                }
            ],
            enroll: null,
            error: null,
            working: false
        })
    function check(id: string, label: string, status: string, detail: string, fix: var): var {
        return {
            id: id,
            label: label,
            status: status,
            detail: detail,
            fix: fix,
            help: null
        };
    }
    function st(fp: var, more: var): var {
        return Object.assign({
            fingerprint: Object.assign({}, fingers, fp ?? {}),
            calendar: Object.assign({}, FakeCalendar.calendarInfo, {
                accounts: FakeAccounts.calendar("")
            }),
            nextcloud: FakeServices.nextcloudPart("idle"),
            connect: FakeConnect.info("ask"),
            settings_window: {
                open: 0,
                page: null,
                source: "nix",
                config: {
                    theme: {
                        scheme: "catppuccin-macchiato",
                        mode: "dark"
                    },
                    bar: {
                        entries: ["workspaces", "spacer", "tray", "clock", "audio", "status"]
                    },
                    connect: {
                        devices: ["Pixel 8"]
                    }
                }
            },
            welcome: {
                enable: true,
                done: true,
                due: false,
                open: 0,
                skipped: [],
                checks: [check("notifications", "Spectra shows the notifications", "ok", "", null), check("polkit", "No other polkit agent", "fail", "hyprpolkitagent runs too: one agent per session", "Remove the other agent from your autostart (e.g. services.hyprpolkitagent.enable = false)"), check("secrets", "A Secret Service keeps the sign-ins", "ok", "", null), check("portal", "xdg-desktop-portal", "ok", "starts on demand", null)],
                checking: false,
                signed_in: true
            }
        }, more ?? {});
    }
    readonly property var base: st(null)
    // wifi-controls: the window without the desktop's title bar, its own buttons (179 WC1).
    readonly property var galleryWindow: Cells.variant === "wifi-controls" ? ({
            ownControls: true,
            frameless: true,
            maximized: false
        }) : null
    readonly property var galleryStates: ({
            "wifi": base,
            "wifi-controls": base,
            "wifi-off": base,
            "wifi-sharing": st(null, {
                modes: ["sharing"]
            }),
            "bluetooth": base,
            "bluetooth-pair": base,
            "bluetooth-sharing": st(null, {
                modes: ["sharing"]
            }),
            "plugins": st(null, {
                plugins: FakePlugins.info("connected")
            }),
            "plugins-sharing": st(null, {
                modes: ["sharing"],
                plugins: FakePlugins.info("connected")
            }),
            "fingerprints": base,
            "fingerprints-add": base,
            "fingerprints-scan": st({
                enroll: {
                    finger: "right-middle-finger",
                    stage: 5,
                    stages: 12,
                    hint: "stage-passed",
                    hints: 5,
                    done: false
                }
            }),
            "nextcloud": base,
            "nextcloud-signout": base,
            "calendar": base,
            "calendar-rejected": st(null, {
                nextcloud: FakeServices.nextcloudPart("signin")
            }),
            "calendar-unused": st(null, {
                calendar: Object.assign({}, FakeCalendar.calendarInfo, {
                    accounts: FakeAccounts.calendar("calendar-unused")
                })
            }),
            "calendar-sharing": st(null, {
                modes: ["sharing"]
            }),
            "music": base,
            "music-rejected": base,
            "music-add": base,
            "music-sharing": st(null, {
                modes: ["sharing"]
            }),
            "home": base,
            "home-empty": base,
            "vault": base,
            "devices": base,
            "devices-off": st(null, {
                connect: Object.assign(FakeConnect.info("one"), {
                    available: false
                })
            }),
            "no-reader": st({
                reader: "none",
                device: "",
                fingers: []
            }),
            "search": base,
            "search-sharing": st(null, {
                modes: ["sharing"]
            }),
            "search-device": base,
            "search-hit": base,
            "no-match": base
        })

    readonly property var vaultFake: ({
            enable: true,
            accounts: [
                {
                    name: "alice@example.org",
                    status: "locked"
                }
            ]
        })
    property bool faking: false
    Connections {
        target: VaultLink
        function onVaultChanged(): void {
            if (page.faking && VaultLink.vault === null)
                VaultLink.vault = page.vaultFake;
        }
    }

    // The Wi-Fi page: connected, a saved network, new ones nearby.
    function wifi(v: string): var {
        const n = FakeRadios.net(v === "wifi-off" ? "off" : "connected");
        return Object.assign(n, {
            scanning: v === "wifi",
            failed: v === "wifi-sharing" ? {
                name: FakeRadios.neighbour.name,
                wrongPassword: true
            } : null,
            networks: [FakeRadios.pixel, FakeRadios.office, FakeRadios.cafe, FakeRadios.neighbour, FakeRadios.fritz]
        });
    }

    Component.onCompleted: setup.start()
    Timer {
        id: setup
        interval: 100
        onTriggered: page.fake()
    }
    function fake(): void {
        faking = true;
        const v = Cells.variant;
        VaultLink.vault = vaultFake;
        Music.fakeInfo = FakeMusic.info({
            place: "window",
            accounts: FakeAccounts.music(v)
        });
        Home.fake = Object.assign(FakeHome.info(false), {
            accounts: FakeAccounts.home(v)
        });
        Cal.CalendarAccounts.sharedFake = FakeAccounts.shared;
        const bt = v === "bluetooth-pair" ? "type" : v === "bluetooth-sharing" ? "code" : "main";
        Router.pinned = {
            "network@1": wifi(v),
            "bluetooth@1": FakeRadios.bt(bt),
            "pairing@1": {
                pairing: FakeRadios.pair(bt)
            }
        };
        NC.Nextcloud.fake = FakeServices.nextcloudInfo();
        Qt.callLater(() => {
            const at = v.startsWith("search") || v === "no-match" ? "bluetooth" : v === "no-reader" ? "wifi" : v.replace(/-.*/, "");
            Settings.show(at);
            if (v === "search" || v === "search-sharing")
                Settings.query = "pixel";
            if (v === "search-device") {
                Settings.query = "connect.dev";
                Settings.pick("option:spectra:connect.devices");
            }
            if (v === "search-hit") {
                Settings.query = "weather.loc";
                Settings.pick("option:spectra:weather.location");
            }
            if (v === "no-match")
                Settings.query = "xyz";
            if (v === "music-add")
                Qt.callLater(() => view.pageItem.adding = "+");
            if (v === "nextcloud-signout")
                Qt.callLater(() => view.pageItem.confirming = "nextcloud");
            if (v === "fingerprints-add")
                Qt.callLater(() => view.pageItem.adding = true);
        });
    }
    Component.onDestruction: {
        faking = false;
        Settings.close();
        VaultLink.vault = null;
        Music.fakeInfo = null;
        Home.fake = null;
        Router.pinned = {};
        NC.Nextcloud.fake = null;
        Cal.CalendarAccounts.sharedFake = null;
    }

    SettingsFacts {}

    Rectangle {
        width: PanelLook.window.width
        height: PanelLook.window.height
        color: Look.surfaceColor("normal")
        Component.onCompleted: Cells.add(Cells.variant, this)

        SettingsView {
            id: view
            anchors.fill: parent
        }
    }
}
