import QtQuick
import "../../../core"
import "../../../modules/welcome"
import ".."

// A sign-in step's status line (the vault, Nextcloud, an app, the room):
// signed in or not, read-only; the step's button opens its own window.
WelcomeRow {
    id: root

    readonly property string step: Welcome.current

    function appLine(app: string): var {
        if (AppAccounts.managedByConfig(app))
            return ["ok", "Managed by config", "The account is declared in your config."];
        if (AppAccounts.noAccount(app))
            return ["", "No account yet", "Its own sign-in opens over this."];
        return ["ok", "Connected", ""];
    }

    readonly property var line: {
        const s = step;
        if (s === "vault") {
            const v = Welcome.vault;
            return v?.signedIn ? ["ok", v.unlocked ? "Signed in, unlocked" : "Signed in, locked", ""] : ["", "Not signed in", "The Passwords app opens its own sign-in; your master password stays there."];
        }
        if (s === "nextcloud") {
            const n = Welcome.nextcloud;
            return n?.signed_in ? ["ok", "Signed in", ""] : n?.signing_in ? ["", "Signing in…", "Finish it on the page the Nextcloud window opened in your browser."] : ["", "Not signed in", "The sign-in opens in your browser."];
        }
        if (s === "room")
            return Welcome.room?.needed ? ["", "No room set", "Home opens on its accounts page, where the room is picked."] : ["ok", "Room set", ""];
        return appLine(s);
    }
    icon: line[0] === "ok" ? "check" : Welcome.words(step).icon
    tone: line[0]
    title: line[1]
    sub: line[2]
    lines: 2
}
