import QtQuick
import "../../../core"
import "../../../modules/welcome"
import "../../../modules/vault"
import "../../../modules/music"
import "../../../modules/calendar"
import "../../../modules/home"
import "../../../contracts" as Contracts
import "../../../modules/polkit"

// Binds the other modules' facts into Welcome and carries out the steps
// that open another module's window: the vault's own sign-in (its accounts
// page) and home's room. Only what the steps show: the vault signed in and
// locked or not, never an account's name.
Item {
    Contracts.Network {
        id: network
    }
    Binding {
        target: Welcome
        property: "vault"
        value: VaultLink.vault !== null ? {
            signedIn: (VaultLink.vault.accounts ?? []).length > 0,
            unlocked: (VaultLink.vault.accounts ?? []).some(a => a.status === "unlocked")
        } : null
    }
    Binding {
        target: Welcome
        property: "apps"
        value: ({
                music: Music.enabled && Music.status !== "no_service",
                calendar: Calendar.enabled,
                home: Home.available
            })
    }
    // The shell's own window or panel a step opened (the other apps'
    // windows the module finds by their class).
    Binding {
        target: Welcome
        property: "piece"
        value: {
            const s = Welcome.current;
            if (s === "room" || s === "home")
                return Home.overviewOpen;
            if (s === "music")
                return Music.openOn !== "";
            return false;
        }
    }
    // Wi-Fi: wired or connected passes its step by itself.
    Binding {
        target: Welcome
        property: "net"
        value: network.state.present ? {
            wired: network.state.wired !== null,
            connected: network.state.current !== null && !network.state.current.connecting
        } : null
    }
    // Spectra's polkit sheet is up: the welcome is not mapped over it.
    Binding {
        target: Welcome
        property: "prompt"
        value: Polkit.open
    }
    Binding {
        target: Welcome
        property: "room"
        value: Home.available ? {
            needed: Home.info.status === "no_area"
        } : null
    }

    Connections {
        target: Welcome

        function onActionAsked(step: string): void {
            if (step === "vault") {
                // The service keeps "open the accounts page" for the app.
                VaultLink.send({
                    type: "accounts_open"
                });
                PasswordsApp.open();
            } else if (step === "room") {
                Home.openOverview("");
                Home.showAccounts(true);
            } else if (step === "nextcloud") {
                Daemon.send({
                    type: "nextcloud",
                    op: "sign_in"
                });
            }
        }
    }
}
