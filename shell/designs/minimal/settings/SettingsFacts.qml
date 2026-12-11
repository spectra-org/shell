import QtQuick
import "../../../core"
import "../../../modules/settings"
import "../../../modules/vault"
import "../../../modules/music"
import "../../../modules/calendar"
import "../../../modules/home"
import "../../../modules/fingerprint"

// Binds which apps are present into Settings: each gets its account row.
// Nextcloud from the daemon's state (its client's part). Fingerprint's
// asks (`spectra fingerprint`, spectra:fingerprints) open or close the
// window at Fingerprints; referencing it here makes those work from load.
QtObject {
    property Binding apps: Binding {
        target: Settings
        property: "apps"
        value: ({
                music: Music.enabled && Music.status !== "no_service",
                calendar: Calendar.enabled,
                home: Home.available,
                nextcloud: (Daemon.state?.nextcloud ?? null) !== null,
                vault: VaultLink.vault !== null
            })
    }
    property Connections fingerprint: Connections {
        target: Fingerprint
        function onPageAsked(show: bool): void {
            if (show)
                Settings.show("fingerprints");
            else
                Settings.close();
        }
    }
}
