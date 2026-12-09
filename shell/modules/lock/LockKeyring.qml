import Quickshell
import QtQuick
import "../../core"

// The lock's keyring step (KR1): a finger gives pam_gnome_keyring no
// secret, so when the login keyring is locked a matched finger keeps the
// lock one step and asks for the password; Esc or 10 s without a key skip
// it (`skipped`). Data only; Lock owns it.
Scope {
    id: root

    // The login keyring as the daemon last read it: true, false or null.
    property var locked: null
    // The step is shown: the field asks for the keyring's password.
    property bool step: false
    // Set by Lock: PAM runs (the timer waits on it).
    property bool busy: false

    signal skipped

    // A new lock: forget the step and the last reading; ask again when a
    // finger may run.
    function check(ask: bool) {
        end();
        locked = null;
        if (ask)
            Daemon.send({
                type: "keyring_check"
            });
    }

    function begin() {
        step = true;
        timer.restart();
    }

    function end() {
        step = false;
        timer.stop();
    }

    function skip() {
        if (!step)
            return;
        LockDebug.log("", "keyring step skipped");
        end();
        skipped();
    }

    // A key or a failed try: the step waits on.
    function poke() {
        if (step && !busy)
            timer.restart();
    }

    function hold() {
        timer.stop();
    }

    Timer {
        id: timer
        interval: 10000
        onTriggered: if (!root.busy)
            root.skip()
    }

    Connections {
        target: Daemon

        function onMessage(msg) {
            if (msg.type === "keyring_state")
                root.locked = msg.locked ?? null;
        }
    }
}
