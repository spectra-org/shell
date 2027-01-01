import QtQuick
import "../shell/core"
import "../shell/modules/welcome"
import "../shell/modules/welcome/steps.js" as Steps
import "../shell/modules/vault"
import "../shell/modules/music"
import "../shell/modules/home"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/welcome"
import "../shell/designs/minimal/apps"
import "../shell/designs/minimal/panels"

// The welcome on the first login (173, WV1): its window (the fixed card with
// the step rail) floating on a 1536 x 960 laptop screen, one picture per step. The daemon's
// state.welcome (checks), the fingerprint part (a reader, an enroll), the
// apps' services (no music account, the calendar's account from config,
// home without a room) and the Wi-Fi (network@1, pinned) are fake input;
// WelcomeFacts and the module derive the steps. The welcome is opened and
// walked to the step (Continue, or Skip where its goal is not reached), so
// the rail marks are the module's own. Render with GALLERY_CELLS=1.
//   (states) hello; wifi, wifi-password, wifi-error, wifi-connected (Wi-Fi
//   not connected at open); vault, vault-open (its window out: the pill),
//   music, calendar, room (wired: the Wi-Fi step passed by itself);
//   fp-pick, fp-scan, fp-retry, fp-done, fp-failed; checks, checks-pending,
//   done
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
    readonly property var checks: [check("notifications", "Spectra shows the notifications", "ok", "", null), check("polkit", "No other polkit agent", "fail", "hyprpolkitagent runs too: one agent per session", "Remove the other agent from your autostart (e.g. services.hyprpolkitagent.enable = false)"), check("secrets", "A Secret Service keeps the sign-ins", "ok", "GNOME Keyring", null), check("keyring", "The default keyring is unlocked", "warn", "locked", "Unlock it at login: security.pam.services.<your greeter>.enableGnomeKeyring = true"), check("portal", "xdg-desktop-portal", "ok", "starts on demand", null), check("portal-hyprland", "The portal's Hyprland backend (screen sharing)", "ok", "", null), check("session", "Spectra runs under graphical-session.target", "ok", "spectra.service", null), check("extra:0", "Tailscale is up", "fail", "tailscale: exit 1", "sudo tailscale up")]
    readonly property var pending: checks.map(c => Object.assign({}, c, {
            status: "pending",
            detail: "",
            fix: null
        }))
    function scan(stage: int, hint: string, hints: int, done: bool): var {
        return {
            finger: "right-index-finger",
            stage: stage,
            stages: 12,
            hint: hint,
            hints: hints,
            done: done
        };
    }
    function st(o: var): var {
        return {
            welcome: {
                enable: true,
                done: false,
                due: false,
                open: 0,
                skipped: [],
                checks: o.checks ?? page.checks,
                checking: o.checking ?? false,
                signed_in: false
            },
            fingerprint: {
                enable: true,
                reader: "ready",
                device: "Goodix MOC Fingerprint Sensor",
                scan_type: "press",
                fingers: [
                    {
                        finger: "left-index-finger",
                        added: 1764633600
                    }
                ],
                enroll: o.enroll ?? null,
                error: o.error ?? null
            },
            calendar: Object.assign({}, FakeCalendar.calendarInfo, {
                accounts: [
                    {
                        name: "nextcloud",
                        source: "config"
                    }
                ]
            })
        };
    }
    // wifi-controls: the window without the desktop's title bar, its own buttons (179 WC1).
    readonly property var galleryWindow: Cells.variant === "wifi-controls" ? ({
            ownControls: true,
            frameless: true,
            maximized: false
        }) : null
    readonly property var galleryStates: ({
            "hello": st({}),
            "wifi-controls": st({}),
            "wifi": st({}),
            "wifi-password": st({}),
            "wifi-error": st({}),
            "wifi-connected": st({}),
            "vault": st({}),
            "vault-open": st({}),
            "music": st({}),
            "calendar": st({}),
            "room": st({}),
            "fp-pick": st({}),
            "fp-scan": st({
                enroll: scan(5, "stage-passed", 5, false)
            }),
            "fp-retry": st({
                enroll: scan(5, "finger-not-centered", 6, false)
            }),
            "fp-done": st({
                enroll: scan(12, "completed", 13, true)
            }),
            "fp-failed": st({
                enroll: scan(7, "failed", 8, false),
                error: "failed"
            }),
            "checks": st({}),
            "checks-pending": st({
                checks: page.pending,
                checking: true
            }),
            "done": st({})
        })

    // The Wi-Fi of a state: not connected for the Wi-Fi step (it applies at
    // open), wired for the others (it was passed by itself).
    function wifi(v: string): var {
        const none = Object.assign(FakeRadios.net("none"), {
            networks: [FakeRadios.home, FakeRadios.pixel, FakeRadios.cafe, FakeRadios.neighbour, FakeRadios.office, FakeRadios.fritz]
        });
        if (v === "wifi" || v === "hello")
            return Object.assign(none, {
                scanning: true
            });
        if (v === "wifi-password" || v === "wifi-connected")
            return none;
        if (v === "wifi-error")
            return Object.assign(none, {
                failed: {
                    name: "Neighbour-5G",
                    wrongPassword: true
                }
            });
        return FakeRadios.net("eth");
    }

    function pin(net: var): void {
        Router.pinned = {
            "network@1": net
        };
    }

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
        const v = Cells.variant;
        VaultLink.vault = vaultFake;
        pin(wifi(v));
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
        Qt.callLater(() => walk(v));
    }
    // Opens the welcome and walks to the state's step as a person would.
    function walk(v: string): void {
        Welcome.show();
        const target = v.startsWith("wifi") ? "wifi" : v.startsWith("fp-") ? "fingerprint" : v.startsWith("checks") ? "checks" : v === "vault-open" ? "vault" : v;
        for (let i = 0; i < 20 && Welcome.current !== target; i++) {
            if (Steps.hasGoal(Welcome.current) && !Welcome.stepDone(Welcome.current))
                Welcome.skip();
            else
                Welcome.next();
        }
        if (v === "vault-open")
            Welcome.appOpen = true;
        if (v === "wifi-connected")
            pin(FakeRadios.net("connected"));
        if (v === "wifi-password" || v === "wifi-error")
            Qt.callLater(() => {
                const p = view.page;
                p.opened = "Neighbour-5G";
                p.typed = v === "wifi-error" ? "sunflower41" : "sunflower41!";
                p.reveal = v === "wifi-error";
            });
    }
    Component.onDestruction: {
        faking = false;
        Welcome.close();
        VaultLink.vault = null;
        Router.pinned = {};
        Music.fakeInfo = null;
        Home.fake = null;
        Welcome.appOpen = false;
    }

    AppAccountsFacts {}
    WelcomeFacts {}

    // The welcome's window over a desktop on a laptop's screen, or while a step's own
    // window is out ("vault-open") only the waiting pill (as WelcomeHost).
    Item {
        id: cell
        width: 1536
        height: 960
        Component.onCompleted: Cells.add(Cells.variant, this)

        // A desktop behind the window.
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
        // The welcome's window, floating at the card's size.
        WelcomeView {
            id: view
            width: PanelLook.card.width
            height: PanelLook.card.height
            anchors.centerIn: parent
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
