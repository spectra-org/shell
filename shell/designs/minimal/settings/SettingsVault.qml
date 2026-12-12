import QtQuick
import "../../../core"
import "../../../modules/vault"
import ".."
import "../blocks"

// Settings › Passwords (178): the vault's sign-in stays in the vault's own
// processes, so this only says how it stands (signed in, locked; never a
// name) and its main button opens the vault's accounts page, as the
// welcome's step does.
//   the frame's: hasMain, mainText, mainIcon, mainEnabled, main()
Item {
    id: root

    readonly property var vault: VaultLink.vault
    readonly property var accounts: vault?.accounts ?? []
    readonly property bool signedIn: accounts.length > 0
    readonly property bool unlocked: accounts.some(a => a.status === "unlocked")
    readonly property bool fill: true

    readonly property bool hasMain: true
    readonly property string mainText: signedIn ? "Open Passwords" : "Sign in…"
    readonly property string mainIcon: "open_in_new"
    readonly property bool mainEnabled: vault !== null
    function main(): void {
        // The service keeps "open the accounts page" for the app.
        VaultLink.send({
            type: "accounts_open"
        });
        PasswordsApp.open();
    }

    implicitHeight: 0

    SettingsNotice {
        anchors.fill: parent
        icon: root.vault === null ? "key_off" : root.unlocked ? "lock_open" : "lock"
        title: root.vault === null ? "The vault isn't running" : !root.signedIn ? "Not signed in" : root.unlocked ? "Signed in · unlocked" : "Signed in · locked"
        text: root.vault === null ? "Spectra starts it with the shell; check [vault] in your config." : "Its sign-in, master password and unlock stay in the vault's own window: nothing of it passes through Settings."
    }
}
