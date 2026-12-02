import Quickshell
import Quickshell.Hyprland
import QtQuick
import Quickshell.Wayland
import "../../core"
import "../../modules/vault"
import "../../modules/sharing"
import "../../modules/lock"
import "vault"
import "../../modules/vault/fillkey.js" as FillKey

// Spectra's side of the vault (105): tells the vault service when the
// screen is shared (privacy, 010) and when Spectra's lock engages (093;
// the vault locks with it), and shows the SSH agent's question (VS1) on the
// focused monitor, under the top edge, with the keyboard while it is open.
// Nothing shows and nothing is sent while the vault service is not there.
Item {
    id: host

    readonly property var ask: VaultLink.asks.length > 0 ? VaultLink.asks[0] : null
    // The Passwords app is its own process; the shell has its
    // global spectra:passwords and `qs ipc call passwords`, which pass on to it.
    readonly property var passwords: PasswordsApp

    // privacy.vault (127; the sharing preset holds it while sharing).
    readonly property bool hideRows: Daemon.setting("privacy.vault", Sharing.active) === true
    onHideRowsChanged: VaultLink.send({
        type: "sharing",
        on: hideRows
    })

    function tell(): void {
        VaultLink.send({
            type: "sharing",
            on: host.hideRows
        });
        if (Lock.locked)
            VaultLink.send({
                type: "screen_locked"
            });
    }

    Connections {
        target: VaultLink
        function onConnectedChanged() {
            if (VaultLink.connected)
                host.tell();
        }
    }
    Connections {
        target: Lock
        function onLockedChanged() {
            if (Lock.locked)
                VaultLink.send({
                    type: "screen_locked"
                });
        }
    }

    // The Fill hotkey (105 autofill): the service finds the focused window
    // and field itself and asks with its own sheet (WL1). Not running yet:
    // started, and the fill sent once it answers (within 10 s).
    property bool fillPending: false
    function fill(): void {
        if (VaultLink.connected) {
            VaultLink.send({
                type: "fill"
            });
            return;
        }
        host.fillPending = true;
        fillGiveUp.restart();
        VaultLink.ensure();
    }
    // Both fill keys fill on release (fillkey.js says why).
    property var fillKeyState: FillKey.initial()
    function fillKey(what: string): void {
        const r = FillKey[what](host.fillKeyState, Date.now());
        host.fillKeyState = r.state;
        if (r.arm)
            fillKeyFallback.restart();
        else if (what !== "timeout")
            fillKeyFallback.stop();
        if (r.fire)
            host.fill();
    }
    Timer {
        id: fillKeyFallback
        interval: FillKey.fallbackMs
        onTriggered: host.fillKey("timeout")
    }
    Timer {
        id: fillGiveUp
        interval: 10000
        onTriggered: host.fillPending = false
    }
    Connections {
        target: VaultLink
        function onConnectedChanged() {
            if (VaultLink.connected && host.fillPending) {
                host.fillPending = false;
                VaultLink.send({
                    type: "fill"
                });
            }
        }
    }
    GlobalShortcut {
        appid: "spectra"
        name: "vault_fill"
        description: "Fill a login from the vault into the focused app"
        onPressed: host.fillKey("press")
        onReleased: host.fillKey("release")
    }
    // The autofill bubble with the keyboard at the login
    // field that has the focus (else WL1, as spectra:vault_fill).
    GlobalShortcut {
        appid: "spectra"
        name: "passwords_fill"
        description: "Autofill: the logins for the focused field"
        onPressed: host.fillKey("press")
        onReleased: host.fillKey("release")
    }

    function answer(allow: bool, remember: bool): void {
        if (host.ask)
            VaultLink.send({
                type: "ssh_answer",
                id: host.ask.id,
                allow: allow,
                remember: remember
            });
    }

    // Made only while a question is open.
    LazyLoader {
        active: host.ask !== null

        PanelWindow {
            id: win

            readonly property bool active: host.ask !== null && !Lock.locked

            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0] ?? null
            anchors.top: true
            implicitWidth: card.width + 2 * Look.shadowRoom
            implicitHeight: card.height + 2 * Look.shadowRoom + Look.space.lg
            exclusiveZone: 0
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "spectra-vault-ssh"
            WlrLayershell.keyboardFocus: active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            color: "transparent"
            visible: active

            VaultSshCard {
                id: card
                x: Look.shadowRoom
                y: Look.space.lg
                ask: host.ask
                onAnswered: (allow, remember) => host.answer(allow, remember)
            }
            Component.onCompleted: card.forceActiveFocus()
            onActiveChanged: {
                if (active)
                    card.forceActiveFocus();
            }
        }
    }
}
