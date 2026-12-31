import QtQuick
import "../../../core"
import "../../../modules/settings"
import "../../../modules/vault"
import "../../../modules/music"
import "../../../modules/calendar"
import "../../../modules/home"
import "../../../modules/fingerprint"
import "../../../contracts" as Contracts
import "../../../modules/phone"

// Binds which apps are present into Settings: each gets its account row;
// and what the search finds inside the pages (networks, Bluetooth and
// Connect devices, the apps' accounts by name).
// Nextcloud from the daemon's state (its client's part). Fingerprint's
// asks (`spectra fingerprint`, spectra:fingerprints) open or close the
// window at Fingerprints; referencing it here makes those work from load.
QtObject {
    id: facts

    readonly property var network: Contracts.Network {}
    readonly property var bluetooth: Contracts.Bluetooth {}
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
    property Binding sources: Binding {
        target: Settings
        property: "sources"
        value: ({
                networks: (facts.network.state.current ? [Object.assign({
                            current: true
                        }, facts.network.state.current)] : []).concat(facts.network.state.networks ?? []),
                bluetooth: facts.bluetooth.state.paired.map(d => Object.assign({
                        paired: true
                    }, d)).concat(facts.bluetooth.state.found),
                devices: Connect.info.devices ?? [],
                accounts: [].concat((Calendar.info?.accounts ?? []).map(a => ({
                            page: "calendar",
                            app: "Calendar",
                            name: a.name
                        })), (Music.accounts ?? []).map(a => ({
                            page: "music",
                            app: "Music",
                            name: a.name
                        })), (Home.info?.accounts ?? []).map(a => ({
                            page: "home",
                            app: "Home",
                            name: a.name
                        })))
            })
    }
    property Connections fingerprint: Connections {
        target: Fingerprint
        function onPageAsked(show: bool): void {
            if (show)
                Settings.show("fingerprints");
            else
                Settings.toggle();
        }
    }
}
