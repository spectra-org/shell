import Quickshell
import QtQuick
import "../../../core"
import "../../../modules/music"
import "../../../modules/calendar"
import "../../../modules/home"

// Binds each app's own facts (its link in the shell) into AppAccounts and
// opens an app's Add account when asked: music its window (or panel), the
// calendar its window, both on their accounts page while there is no
// account; home its overview on the Accounts page.
Scope {
    Binding {
        target: AppAccounts
        property: "music"
        value: ({
                none: Music.status === "no_account",
                config: Music.accounts.some(a => a.source === "config")
            })
    }
    Binding {
        target: AppAccounts
        property: "calendar"
        value: ({
                none: Calendar.noAccounts,
                config: (Calendar.info.accounts ?? []).some(a => a.source === "config")
            })
    }
    Binding {
        target: AppAccounts
        property: "home"
        value: Home.available ? {
            none: Home.info.status === "no_url" && (Home.info.accounts ?? []).length === 0,
            config: (Home.info.accounts ?? []).some(a => a.source === "config")
        } : null
    }

    Connections {
        target: AppAccounts

        function onAddAsked(app: string): void {
            if (app === "music") {
                Music.openPanel(Music.focusedScreen());
            } else if (app === "calendar") {
                CalendarApp.open();
            } else if (app === "home") {
                Home.openOverview("");
                Home.showAccounts(true);
            }
        }
    }
}
