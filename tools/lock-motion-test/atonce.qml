// At-once locks, off-screen (192): a lock asked for while a sleep is coming
// or at the session start is whole from the view's creation (no see-through,
// content and backdrop at rest, the drawer out) and reported at once; a
// lock-in under way when a sleep comes ends there; a running lock-in holds
// the report. The shell's own lock at start: only with `at_start` in the
// (cached) state and no marker for this Hyprland instance (run.sh sets one).
import Quickshell
import Quickshell.Io
import QtQuick
import "shell/core"
import "shell/modules/lock"
import "shell/designs/minimal"

ShellRoot {
    id: shell

    property int failures: 0
    property var view: null
    readonly property string marker: Quickshell.env("XDG_RUNTIME_DIR") + "/spectra/locked-at-start-" + Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")

    function ok(name, cond, detail) {
        console.log("LOCKONCE " + (cond ? "pass " : "FAIL ") + name + (cond ? "" : " (" + detail + ")"));
        if (!cond)
            failures += 1;
    }

    function info(atStart) {
        return Object.assign({}, Lock.defaultInfo, {
            at_start: atStart
        });
    }

    Component {
        id: viewComp

        FloatingWindow {
            property alias view: v
            implicitWidth: 1280
            implicitHeight: 720
            color: "transparent"
            LockView {
                id: v
                anchors.fill: parent
                screenName: "DP-1"
            }
        }
    }

    function state(v) {
        return "seeThrough " + v.seeThrough + ", content " + v.contentOpacity.toFixed(2) + " y " + v.contentY.toFixed(1) + ", backdrop " + v.backdropOpacity.toFixed(2) + ", lockingIn " + v.lockingIn + ", settled " + Lock.settle.settled;
    }

    function whole(v) {
        return !v.seeThrough && v.contentOpacity > 0.999 && Math.abs(v.contentY) < 0.01 && v.backdropOpacity > 0.999 && !v.lockingIn;
    }

    function open() {
        const w = viewComp.createObject(shell);
        w.visible = true;
        return w;
    }

    function close(w) {
        Lock.release();
        w.destroy();
    }

    property var win: null
    property int step: 0

    Timer {
        id: next
        interval: 120
        onTriggered: shell.run()
    }

    function run() {
        step += 1;
        switch (step) {
        case 1:
            // A lock for a sleep: whole from the first frame.
            Daemon.state = {
                lock: info(false),
                lock_at_once: true
            };
            Lock.lock();
            win = open();
            ok("sleep lock whole at creation", whole(win.view), state(win.view));
            break;
        case 2:
            ok("sleep lock still whole", whole(win.view), state(win.view));
            ok("sleep lock settled", Lock.settle.settled && Lock.settle.lockingIn === 0, state(win.view));
            close(win);
            // A normal lock plays its lock-in and holds the report.
            Daemon.state = {
                lock: info(false)
            };
            Lock.lock();
            win = open();
            break;
        case 3:
            ok("normal lock is in its lock-in", win.view.lockingIn && !Lock.settle.settled, state(win.view));
            // The lid closes during the lock-in.
            Daemon.state = {
                lock: info(false),
                lock_at_once: true
            };
            ok("a sleep ends the lock-in at once", whole(win.view), state(win.view));
            break;
        case 4:
            ok("then settled", Lock.settle.settled, state(win.view));
            close(win);
            Daemon.state = {
                lock: info(false)
            };
            // No `at_start`: the shell does not lock at its start.
            Lock.lockAtStart();
            ok("no at_start: no lock at start", !Lock.locked, "locked");
            Daemon.state = {
                lock: info(true),
                cached: true
            };
            Lock.lockAtStart();
            ok("at_start, no marker: locked at start, at once", Lock.locked && Lock.atOnce, "locked " + Lock.locked + " atOnce " + Lock.atOnce);
            win = open();
            ok("start lock whole at creation", whole(win.view), state(win.view));
            break;
        case 5:
            close(win);
            ok("released: no longer at once", !Lock.atOnce, "atOnce");
            markerFile.setText("probe\n");
            break;
        case 6:
            Lock.lockAtStart();
            ok("at_start with the marker: no lock", !Lock.locked, "locked");
            console.log(failures === 0 ? "LOCKONCE OK" : "LOCKONCE FAILED " + failures);
            Qt.quit();
            return;
        }
        next.restart();
    }

    FileView {
        id: markerFile
        path: shell.marker
        blockWrites: true
        printErrors: false
    }

    Component.onCompleted: next.restart()
}
