import QtQuick
import "../shell/core"
import "../shell/modules/welcome"
import "../shell/modules/vault"
import "../shell/modules/music"
import "../shell/modules/home"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/welcome"
import "../shell/designs/minimal/apps"

// The welcome on the first login (173, WL1): the stepper over a monitor,
// one picture per step. The daemon's state.welcome (keys, checks), the
// fingerprint part and the apps' services (no music account, the
// calendar's account from config, home without a room) are fake input;
// WelcomeFacts and the module derive the steps. "vault-open": the vault's
// own window is open over it (no scrim). Render with GALLERY_CELLS=1.
//   (states) hello, vault, vault-open, music, calendar, room, fingerprint,
//            keys, checks, done
Page {
    id: page

    readonly property var keys: ({
            read: true,
            bound: 14,
            opaque: 2,
            unbound: [
                {
                    name: "passwords",
                    label: "Toggle the Passwords app",
                    key: null,
                    line: "hl.bind(\"<key>\", hl.dsp.global(\"spectra:passwords\"), { description = \"spectra:passwords\" })"
                },
                {
                    name: "volume_up",
                    label: "Raise the output volume by [bar.audio] step",
                    key: "XF86AudioRaiseVolume",
                    line: "hl.bind(\"XF86AudioRaiseVolume\", hl.dsp.global(\"spectra:volume_up\"), { description = \"spectra:volume_up\", locked = true, repeating = true })"
                },
                {
                    name: "music",
                    label: "Toggle the music library",
                    key: "SUPER + M",
                    line: "hl.bind(\"SUPER + M\", hl.dsp.global(\"spectra:music\"), { description = \"spectra:music\" })"
                }
            ]
        })
    function check(id: string, label: string, status: string, detail: string, fix: var): var {
        return {
            id: id,
            label: label,
            status: status,
            detail: detail,
            fix: fix,
            help: null
        };
    }
    readonly property var checks: [check("notifications", "Spectra shows the notifications", "ok", "", null), check("polkit", "No other polkit agent", "fail", "hyprpolkitagent runs too: one agent per session", "Remove the other agent from your autostart (e.g. services.hyprpolkitagent.enable = false)"), check("secrets", "A Secret Service keeps the sign-ins", "ok", "", null), check("keyring", "The default keyring is unlocked", "warn", "locked: apps ask for it", "Unlock it at login: security.pam.services.<your greeter>.enableGnomeKeyring = true"), check("portal", "xdg-desktop-portal", "ok", "starts on demand", null), check("portal-hyprland", "The portal's Hyprland backend (screen sharing)", "ok", "", null), check("session", "Spectra runs under graphical-session.target", "ok", "spectra.service", null), check("extra:0", "Tailscale is up", "fail", "tailscale: exit 1", "sudo tailscale up")]
    readonly property var state: ({
            welcome: {
                enable: true,
                done: false,
                due: false,
                open: 0,
                skipped: [],
                keys: page.keys,
                checks: page.checks,
                checking: false,
                signed_in: false
            },
            fingerprint: {
                enable: true,
                reader: "ready",
                device: "Goodix MOC Fingerprint Sensor",
                fingers: []
            },
            calendar: Object.assign({}, Fake.calendarInfo, {
                accounts: [
                    {
                        name: "nextcloud",
                        source: "config"
                    }
                ]
            })
        })
    readonly property var galleryStates: ({
            "hello": page.state,
            "vault": page.state,
            "vault-open": page.state,
            "music": page.state,
            "calendar": page.state,
            "room": page.state,
            "fingerprint": page.state,
            "keys": page.state,
            "checks": page.state,
            "done": page.state
        })

    // After the previous state's page is gone (its onDestruction clears the fakes).
    Component.onCompleted: setup.start()
    Timer {
        id: setup
        interval: 100
        onTriggered: page.fake()
    }
    // No vault service here: its link drops the state on every retry, so the
    // fake answer is put back each time.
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
    function fake(): void {
        faking = true;
        VaultLink.vault = vaultFake;
        Music.fakeInfo = Object.assign(FakeMusic.info({
            place: "window",
            status: "no_account"
        }), {
            accounts: [],
            server: null
        });
        Home.fake = Object.assign(FakeHome.info(false), {
            status: "no_area",
            area: null
        });
        Qt.callLater(() => {
            const v = Cells.variant;
            Welcome.goTo(v === "vault-open" ? "vault" : v);
            if (v === "done")
                Welcome.skipped = ["music", "keys"];
            Welcome.appOpen = v === "vault-open";
        });
    }
    Component.onDestruction: {
        faking = false;
        VaultLink.vault = null;
        Music.fakeInfo = null;
        Home.fake = null;
        Welcome.skipped = [];
        Welcome.appOpen = false;
    }

    AppAccountsFacts {}
    WelcomeFacts {}

    Item {
        id: cell
        width: 1280
        height: 860
        Component.onCompleted: Cells.add(Cells.variant, this)

        // A desktop behind the scrim.
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: Theme.primaryContainer
                }
                GradientStop {
                    position: 1
                    color: Theme.tertiaryContainer
                }
            }
        }
        WelcomeView {
            anchors.fill: parent
            behind: Welcome.appOpen
        }
    }
}
