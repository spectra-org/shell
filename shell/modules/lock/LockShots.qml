pragma Singleton

import Quickshell
import QtQuick
import "../../core"
import "../capture"

// Desktop snapshots for the lock motion. Taken BEFORE the session
// lock engages: under a session lock the compositor's screen copy no longer
// shows the desktop (it came out black, the lock-in started from black).
// The design registers one shooter per screen (a screen copy in a window that
// is on screen anyway); lock() waits for their shots, at most `capMs`, then
// locks. A shot is an ItemGrabResult; its `url` shows it in any window.
// Data only, no visuals.
Singleton {
    id: root

    // How long lock() may wait for the shots.
    readonly property int capMs: 400
    // Experimental, off unless SPECTRA_LOCK_SNAPSHOT=1: a grab of a screen
    // copy may come out black (a live test showed a black start with it).
    property bool wanted: Quickshell.env("SPECTRA_LOCK_SNAPSHOT") === "1"

    // name -> ItemGrabResult, kept until the unlock.
    property var shots: ({})
    // Screens whose shooter can shoot now (its window is on screen).
    property var shooters: ({})
    // True while shooting; `claimed` once the daemon acknowledged that the
    // copies are spectra's own, or at once without a daemon.
    property bool active: false
    property bool claimed: false
    // Screens still to shoot.
    property var waitingFor: []
    property var then: null

    function register(name: string, on: bool): void {
        if (name === "")
            return;
        const next = Object.assign({}, shooters);
        if (on)
            next[name] = true;
        else
            delete next[name];
        shooters = next;
    }

    // Shoots every registered screen, then runs `done` (also when there is
    // nothing to shoot, at once, and after `capMs` at the latest).
    function start(done: var): void {
        shots = {};
        waitingFor = Object.keys(shooters);
        if (waitingFor.length === 0) {
            done();
            return;
        }
        LockDebug.log("", "snapshots start: " + waitingFor.join(", "));
        then = done;
        claimed = false;
        active = true;
        cap.restart();
        // Hyprland reports every screen copy as a screencast: without the
        // claim the daemon takes it for a share (sharing wallpaper, hidden
        // entries). Without a daemon nothing tracks shares.
        if (Daemon.connected) {
            Capture.claim(waitingFor, acked => {
                if (!root.active)
                    return;
                if (acked)
                    root.claimed = true;
                else
                    root.finish();
            });
        } else {
            claimed = true;
        }
    }

    function done(name: string, result: var): void {
        if (!active || !waitingFor.includes(name))
            return;
        const next = Object.assign({}, shots);
        LockDebug.log(name, "snapshot grabbed: " + String(result?.url ?? ""));
        next[name] = result;
        shots = next;
        waitingFor = waitingFor.filter(n => n !== name);
        if (waitingFor.length === 0)
            finish();
    }

    function finish(): void {
        if (!active)
            return;
        LockDebug.log("", "snapshots done: " + Object.keys(shots).join(", ") + (waitingFor.length > 0 ? "; missing " + waitingFor.join(", ") : ""));
        active = false;
        claimed = false;
        waitingFor = [];
        cap.stop();
        const t = then;
        then = null;
        if (t)
            t();
    }

    function clear(): void {
        shots = {};
    }

    // The shot's url for `name` ("" for none).
    function urlFor(name: string): string {
        const s = shots[name];
        return s ? String(s.url) : "";
    }

    Timer {
        id: cap
        interval: root.capMs
        onTriggered: root.finish()
    }
}
