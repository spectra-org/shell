import Quickshell
import QtQuick
import "../../../core"
import "../../../modules/welcome"
import ".."
import "../blocks"

// What a step shows under its text: a status line (signed in, an account,
// the room, a finger), the keys, the checks or the summary. Read-only.
Loader {
    id: root

    readonly property string step: Welcome.current

    function appLine(app: string): var {
        if (AppAccounts.managedByConfig(app))
            return ["ok", "Managed by config", "The account is declared in your config."];
        if (AppAccounts.noAccount(app))
            return ["", "No account yet", "Its own sign-in opens over this."];
        return ["ok", "Connected", ""];
    }

    width: parent?.width ?? 0
    sourceComponent: step === "keys" ? keys : step === "checks" ? checks : step === "done" ? done : step === "hello" ? hello : status

    Component {
        id: keys
        WelcomeKeys {}
    }
    Component {
        id: checks
        WelcomeChecks {}
    }
    Component {
        id: done
        WelcomeDone {}
    }

    Component {
        id: hello
        Column {
            spacing: Look.space.md

            WelcomeRow {
                icon: "palette"
                title: "Design " + (Quickshell.env("SPECTRA_DESIGN") || "minimal") + " · style " + (Daemon.state?.look?.style ?? "filled")
                sub: "programs.spectra.shell.settings.look"
            }
            WelcomeRow {
                icon: "contrast"
                title: ["Theme", Daemon.state?.theme?.scheme ?? "", "(" + (Daemon.state?.theme?.mode ?? "dark") + ")"].filter(s => s !== "").join(" ")
                sub: "programs.spectra.shell.settings.theme"
            }
        }
    }

    Component {
        id: status
        WelcomeRow {
            readonly property var line: {
                const s = root.step;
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
                if (s === "fingerprint") {
                    const n = (Welcome.fingerprint?.fingers ?? []).length;
                    return n > 0 ? ["ok", n === 1 ? "1 finger added" : n + " fingers added", Welcome.fingerprint?.device ?? ""] : ["", "No finger yet", Welcome.fingerprint?.device ?? ""];
                }
                return root.appLine(s);
            }
            icon: line[0] === "ok" ? "check" : Welcome.words(root.step).icon
            tone: line[0]
            title: line[1]
            sub: line[2]
        }
    }
}
