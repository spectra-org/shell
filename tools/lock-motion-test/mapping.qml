// Lock snapshot checks, off-screen, no lock surface, no PAM:
// - the desktop shots are taken BEFORE the lock engages (under a session
//   lock a screen copy comes out black), and lock() waits for them at most
//   LockShots.capMs;
// - a session lock surface is completed with the primary screen and gets
//   its own screen right after: each view shows its own screen's shot,
//   never the primary's, and drops a shot whose screen changes later.
import Quickshell
import QtQuick
import "shell/modules/lock"
import "shell/designs/minimal"

ShellRoot {
    Item {
        id: root

        property int failures: 0
        property var view: null

        width: 1280
        height: 720

        Component {
            id: viewComp
            LockView {
                width: 1280
                height: 720
            }
        }

        function expect(what, ok) {
            if (!ok)
                failures += 1;
            console.log("LOCKMAP", ok ? "ok:" : "FAIL:", what);
        }

        Component.onCompleted: {
            // A registered shooter: lock() waits for its shot (snapshots on).
            LockShots.wanted = true;
            LockShots.register("DP-2", true);
            Lock.lock();
            expect("lock() shoots first and does not lock yet", LockShots.active && !Lock.locked);
            LockShots.done("DP-2", {
                url: "file:///nonexistent/dp2.png"
            });
            expect("the shot is in: locked", Lock.locked && !LockShots.active);
            expect("the shot is kept for its screen", LockShots.urlFor("DP-2") === "file:///nonexistent/dp2.png");

            // As Quickshell does: complete the surface with the primary
            // screen's name, then set its own in the same turn.
            const s = LockShots.shots;
            s["DP-1"] = {
                url: "file:///nonexistent/dp1.png"
            };
            LockShots.shots = s;
            view = viewComp.createObject(root, {
                screenName: "DP-1"
            });
            view.screenName = "DP-2";
            step1.start();
        }

        Timer {
            id: step1
            interval: 100
            onTriggered: {
                root.expect("the view shows its own screen's shot (DP-2), not the primary's", root.view.shotName === "DP-2");
                // Its screen changes after the lock-in started: drop it.
                root.view.waiting = false;
                root.view.screenName = "DP-3";
                root.expect("a shot whose screen changed after the start is dropped", root.view.shotName === "");

                // No shot in time: lock() locks after the cap anyway.
                Lock.release();
                root.expect("unlocked: the shots are gone", LockShots.urlFor("DP-2") === "");
                LockShots.register("DP-9", true);
                Lock.lock();
                step2.start();
            }
        }

        Timer {
            id: step2
            interval: LockShots.capMs + 150
            onTriggered: {
                root.expect("no shot within the cap: locked anyway", Lock.locked && !LockShots.active);
                console.log(root.failures === 0 ? "LOCKMAP OK" : "LOCKMAP FAILED");
                Qt.quit();
            }
        }
    }
}
