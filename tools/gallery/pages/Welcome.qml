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

// The welcome on the first login (173, WL1): the stepper in its window,
// one picture per step. The daemon's state.welcome (checks), the
// fingerprint part and the apps' services (no music account, the
// calendar's account from config, home without a room) are fake input;
// WelcomeFacts and the module derive the steps. "vault-open": the vault's
// own window is out (the waiting pill). Render with GALLERY_CELLS=1.
//   (states) hello, vault, vault-open, music, calendar, room, fingerprint,
//            checks, done
Page {
    id: page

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
                Welcome.skipped = ["music", "fingerprint"];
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

    // The welcome's window (its floating size), or while a step's own
    // window is out ("vault-open") the waiting pill over a desktop.
    Item {
        id: cell
        width: Welcome.appOpen ? 1280 : 35 * Look.space.lg + 2 * Look.space.xxl
        height: Welcome.appOpen ? 300 : 820
        Component.onCompleted: Cells.add(Cells.variant, this)

        Rectangle {
            anchors.fill: parent
            visible: Welcome.appOpen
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
        Rectangle {
            anchors.fill: parent
            visible: !Welcome.appOpen
            color: Look.surfaceColor("low")
        }
        WelcomeView {
            anchors.fill: parent
            visible: !Welcome.appOpen
        }
        WelcomeWaitBar {
            visible: Welcome.appOpen
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Look.space.xl + Look.space.md
        }
    }
}
