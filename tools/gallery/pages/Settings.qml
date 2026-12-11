import QtQuick
import "../shell/core"
import "../shell/modules/settings"
import "../shell/modules/vault"
import "../shell/modules/music"
import "../shell/modules/home"
import "../shell/designs/minimal"
import "../shell/designs/minimal/panels"
import "../shell/designs/minimal/settings"

// The settings window (178, SE2 + SE1's search), its content at
// PanelLook.window: the grouped rail with every page present (a reader,
// the four apps and the vault: the fake services), each page a
// placeholder for now. Opened at the state's page as `spectra settings
// <page>` would; the search states type into the field.
//   (states) wifi, fingerprints, music, about, search ("blue"), no-match
Page {
    id: page

    margin: 0

    readonly property var base: ({
            fingerprint: {
                enable: true,
                reader: "ready",
                fingers: []
            },
            calendar: Fake.calendarInfo,
            nextcloud: FakeServices.nextcloudPart("idle")
        })
    readonly property var galleryStates: ({
            "wifi": base,
            "fingerprints": base,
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

    Component.onCompleted: setup.start()
    Timer {
        id: setup
        interval: 100
        onTriggered: page.fake()
    }
    function fake(): void {
        faking = true;
        VaultLink.vault = vaultFake;
        Music.fakeInfo = FakeMusic.info({
            place: "window"
        });
        Home.fake = FakeHome.info(false);
        Qt.callLater(() => {
            const v = Cells.variant;
            Settings.show(v === "search" || v === "no-match" ? "bluetooth" : v);
            if (v === "search")
                Settings.query = "blue";
            if (v === "no-match")
                Settings.query = "xyz";
        });
    }
    Component.onDestruction: {
        faking = false;
        Settings.close();
        VaultLink.vault = null;
        Music.fakeInfo = null;
        Home.fake = null;
    }

    SettingsFacts {}

    Rectangle {
        width: PanelLook.window.width
        height: PanelLook.window.height
        color: Look.surfaceColor("normal")
        Component.onCompleted: Cells.add(Cells.variant, this)

        SettingsView {
            anchors.fill: parent
        }
    }
}
