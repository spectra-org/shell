import QtQuick
import "../../../core"
import "../../../modules/settings"
import "../../../modules/vault"
import "../../../modules/music"
import "../../../modules/calendar"
import "../../../modules/home"

// Binds which apps are present into Settings: each gets its account row.
// Nextcloud from the daemon's state (its client's part).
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
}
