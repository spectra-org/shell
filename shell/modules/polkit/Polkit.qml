pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Polkit
import QtQuick
import "../../core"
import "flow.js" as Flow

// The shell as the session's polkit agent (172). Data only: the open
// request (Quickshell's AuthFlow), where to show it, and the answers. The
// password goes from the dialog straight to `submit()`; nothing about a
// request is logged beyond its action id, kept, or sent to the daemon.
Singleton {
    id: root

    // [polkit] from the daemon's live state; kept while the daemon is away,
    // so a daemon restart does not drop an open request.
    property bool enabled: false
    property string details: "collapsed"
    function sync(): void {
        if (!Daemon.live)
            return;
        root.enabled = Daemon.state?.polkit?.enable === true;
        root.details = Daemon.state?.polkit?.details ?? "collapsed";
    }
    Connections {
        target: Daemon
        function onStateChanged() {
            root.sync();
        }
        function onLiveChanged() {
            root.sync();
        }
    }
    Component.onCompleted: sync()

    // The design sets it from the lock. While locked no dialog: an open or
    // new request is cancelled (pam_fprintd would hold the reader behind the
    // lock, and a touch meant for unlocking would answer an unseen request).
    property bool locked: false

    readonly property var agent: loader.item
    readonly property bool registered: agent?.isRegistered ?? false
    readonly property var flow: agent?.flow ?? null
    readonly property bool open: flow !== null && !flow.isCompleted && !locked
    // The monitor with the keyboard when the request came; it does not follow.
    property string screenName: ""

    // FO1's wait for the finger: when the finger phase began and the no-match
    // errors since, for the countdown to the password.
    property real fingerSince: 0
    property int fingerFails: 0
    property real now: Date.now()
    readonly property bool fingerPhase: flow !== null && !flow.isResponseRequired && Flow.isFinger(flow.supplementaryMessage)
    readonly property real fingerLeftS: fingerPhase ? Math.max(0, Flow.fingerTimeoutS - (now - fingerSince) / 1000) : Flow.fingerTimeoutS
    readonly property int fingerTriesLeft: Math.max(1, Flow.fingerTries - fingerFails)
    onFingerPhaseChanged: {
        if (fingerPhase && fingerSince === 0) {
            root.fingerSince = Date.now();
            root.now = root.fingerSince;
        }
    }
    Timer {
        interval: 1000
        repeat: true
        running: root.fingerPhase && root.open
        onTriggered: root.now = Date.now()
    }

    function submit(text: string): void {
        if (root.flow?.isResponseRequired)
            root.flow.submit(text);
    }
    function cancel(): void {
        root.flow?.cancelAuthenticationRequest();
    }
    // Restarts PAM for that user (their finger, their password).
    function choose(identity: var): void {
        const all = root.flow?.identities ?? [];
        for (let i = 0; i < all.length; i++)
            if (Flow.same(all[i], identity)) {
                if (root.flow.selectedIdentity !== all[i])
                    root.flow.selectedIdentity = all[i];
                return;
            }
    }

    function cancelLocked(): void {
        if (!root.flow || root.flow.isCompleted)
            return;
        console.log("polkit: request for " + root.flow.actionId + " cancelled: the screen is locked");
        root.flow.cancelAuthenticationRequest();
    }
    onLockedChanged: {
        if (locked)
            cancelLocked();
    }

    LazyLoader {
        id: loader
        active: root.enabled

        PolkitAgent {
            onAuthenticationRequestStarted: {
                root.fingerSince = 0;
                root.fingerFails = 0;
                root.screenName = Hyprland.focusedMonitor?.name ?? "";
                if (root.locked) {
                    root.cancelLocked();
                    return;
                }
                const f = root.flow;
                const mine = Flow.preferred(f?.identities, Quickshell.env("USER") ?? "");
                root.choose(mine);
            }
        }
    }

    Connections {
        target: root.flow
        ignoreUnknownSignals: true
        function onSupplementaryMessageChanged() {
            const f = root.flow;
            if (f.supplementaryIsError && Flow.isFinger(f.supplementaryMessage))
                root.fingerFails += 1;
        }
        function onSelectedIdentityChanged() {
            root.fingerSince = 0;
            root.fingerFails = 0;
        }
        function onAuthenticationFailed() {
            root.fingerSince = 0;
            root.fingerFails = 0;
        }
    }

    // polkitd refuses a second agent for a session (polkit-gnome,
    // hyprpolkitagent): say so once and show nothing.
    property bool warned: false
    Timer {
        interval: 5000
        running: loader.active && !root.registered && !root.warned
        onTriggered: {
            root.warned = true;
            console.warn("polkit: not registered as the session's agent (another one, e.g. polkit-gnome, holds it, or polkitd did not answer); no dialog");
        }
    }
}
