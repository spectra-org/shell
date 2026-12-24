// Fail closed, off-screen: while the lock is up nothing but an accepted
// unlock ends it. A wake (lock_at_once and the finger's sleeping going off,
// a re-arm), a state with no request, the daemon gone (no state), a
// reconnect (hello), the shell's start lock and a repeated lock request all
// keep it locked and the view whole; a few seconds pass with no timer
// releasing it.
import Quickshell
import QtQuick
import "shell/core"
import "shell/modules/lock"
import "shell/designs/minimal"

ShellRoot {
    id: shell

    property int failures: 0
    property var win: null
    property int step: 0
    property var reports: []

    Connections {
        target: Lock
        function onReportedChanged() {
            shell.reports = shell.reports.concat([Lock.reported]);
        }
    }

    function ok(name, cond) {
        console.log("LOCKCLOSED " + (cond ? "pass " : "FAIL ") + name + (cond ? "" : " (locked " + Lock.locked + ", unlocking " + Lock.unlocking + ", reports " + JSON.stringify(reports) + ")"));
        if (!cond)
            failures += 1;
    }

    function held() {
        return Lock.locked && !Lock.unlocking;
    }

    function whole(v) {
        return !v.seeThrough && v.contentOpacity > 0.999 && v.backdropOpacity > 0.999;
    }

    function state(extra) {
        return Object.assign({
            lock: Object.assign({}, Lock.defaultInfo, {
                at_start: true
            })
        }, extra);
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

    Timer {
        id: next
        interval: 150
        onTriggered: shell.run()
    }

    function run() {
        step += 1;
        switch (step) {
        case 1:
            // Locked for a sleep, as before a suspend-then-hibernate.
            Daemon.state = state({
                lock_request: true,
                lock_at_once: true,
                lock_fingerprint: {
                    reader: "off",
                    sleeping: true
                }
            });
            Lock.confirmed = true;
            Lock.lock();
            win = viewComp.createObject(shell);
            win.visible = true;
            ok("locked for the sleep", held());
            break;
        case 2:
            // The wake: the request is gone (the daemon saw `locked`), at once and sleeping end.
            Daemon.state = state({
                lock_request: false,
                lock_at_once: false,
                lock_fingerprint: {
                    reader: "off",
                    sleeping: false,
                    rearm: 1
                }
            });
            ok("a wake keeps it locked", held());
            ok("and whole", whole(win.view));
            break;
        case 3:
            Daemon.state = null;
            ok("the daemon gone (no state) keeps it locked", held());
            Daemon.state = state({});
            Daemon.hello();
            ok("a reconnect keeps it locked", held());
            Lock.lockAtStart();
            Lock.lock();
            ok("the start lock and a repeated request keep it locked", held());
            ok("the finger's fresh window from the config", Lock.finger.freshAfter === 1500);
            break;
        case 4:
            // Long enough for the unlock (2 s) and settle (3 s) timers, had one run.
            next.interval = 3500;
            break;
        case 5:
            ok("seconds later still locked", held());
            ok("still whole", whole(win.view));
            ok("nothing started an unlock", Lock.unlockedBy === "");
            ok("reported locked", Lock.reported);
            reports = [];
            Lock.unlock();
            Lock.finishUnlock();
            ok("an unlock reports one edge, no locked in between", JSON.stringify(reports) === "[false]" && !Lock.locked);
            console.log(failures === 0 ? "LOCKCLOSED OK" : "LOCKCLOSED FAILED " + failures);
            Lock.release();
            Qt.quit();
            return;
        }
        next.restart();
    }

    Component.onCompleted: next.restart()
}
