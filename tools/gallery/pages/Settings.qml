import QtQuick
import "../shell/core"
import "../shell/modules/settings"
import "../shell/modules/vault"
import "../shell/modules/music"
import "../shell/modules/home"
import "../shell/modules/network"
import "../shell/modules/bluetooth"
import "../shell/designs/minimal"
import "../shell/designs/minimal/panels"
import "../shell/designs/minimal/settings"

// The settings window (178, SE2 + SE1's search), its content at
// PanelLook.window: the grouped rail with every page present (a reader,
// the four apps and the vault: the fake services). Wi-Fi and Bluetooth on
// the radios' fakes (Wifi.fake, Bt.fake), Fingerprints on state.fingerprint;
// the rest placeholders for now. Opened at the state's page as `spectra settings
// <page>` would; the search states type into the field.
//   (states) wifi, wifi-off, bluetooth, bluetooth-pair, fingerprints,
//   fingerprints-add, fingerprints-scan, music, about, search ("blue"),
//   no-match (FingerprintEnroll: every state of the Fingerprints page)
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
    function st(fp: var): var {
        return {
            fingerprint: Object.assign({}, fingers, fp ?? {}),
            calendar: Fake.calendarInfo,
            nextcloud: FakeServices.nextcloudPart("idle")
        };
    }
    readonly property var base: st(null)
    readonly property var galleryStates: ({
            "wifi": base,
            "wifi-off": base,
            "bluetooth": base,
            "bluetooth-pair": base,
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
            "music": base,
            "about": base,
            "search": base,
            "no-match": base
        })

    readonly property var vaultFake: ({
            enable: true,
            accounts: []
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
            place: "window"
        });
        Home.fake = FakeHome.info(false);
        Wifi.fake = wifi(v);
        Bt.fake = FakeRadios.bt(v === "bluetooth-pair" ? "type" : "main");
        Qt.callLater(() => {
            const at = v === "search" || v === "no-match" ? "bluetooth" : v.replace(/-.*/, "");
            Settings.show(at);
            if (v === "search")
                Settings.query = "blue";
            if (v === "no-match")
                Settings.query = "xyz";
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
        Wifi.fake = null;
        Bt.fake = null;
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
