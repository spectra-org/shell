// Lock first frames, off-screen: from its creation until the lock-in
// ends, a lock view must never be an opaque base with nothing on it (black;
// a lock surface has no alpha): it shows the desktop image (the snapshot, or
// the wallpaper when the snapshot fails) or the backdrop has fully faded in.
// Checked every 10 ms from the view's creation.
import Quickshell
import QtQuick
import "shell/modules/lock"
import "shell/modules/wallpaper"
import "shell/designs/minimal"

ShellRoot {
    Item {
        id: root

        property int failures: 0
        property var view: null
        property int round: 0
        property double t0: 0
        property int black: 0
        property int ticks: 0
        property int shotTicks: 0

        width: 1280
        height: 720

        Component {
            id: viewComp
            LockView {
                width: 1280
                height: 720
            }
        }

        function startRound() {
            Lock.release();
            const img = Quickshell.shellDir + "/../gallery/icons/covers/c2.png";
            Wallpaper.current = {
                "DP-1": {
                    path: img,
                    fit: "cover",
                    present: true
                }
            };
            // Round 0: a snapshot; 1: one that fails to load; 2: snapshots off (the default).
            LockShots.wanted = round < 2;
            const url = round === 0 ? "file://" + img : "file:///nonexistent/none.png";
            LockShots.register("DP-1", true);
            Lock.lock();
            LockShots.done("DP-1", {
                url: url
            });
            black = 0;
            ticks = 0;
            shotTicks = 0;
            t0 = Date.now();
            view = viewComp.createObject(root, {
                screenName: "DP-1"
            });
            check();
        }

        function check() {
            const v = view;
            // A lock surface has no alpha: whatever is not drawn is black.
            const isBlack = !v.seeThrough && !v.shotShown && v.backdropOpacity < 0.999;
            ticks += 1;
            if (v.shotShown)
                shotTicks += 1;
            if (isBlack) {
                black += 1;
                console.log("LOCKFRAMES black at", Date.now() - t0, "ms: seeThrough", v.seeThrough, "shot", v.shotShown, "backdrop", v.backdropOpacity.toFixed(2));
            }
        }

        Component.onCompleted: startRound()

        Timer {
            interval: 10
            repeat: true
            running: true
            onTriggered: {
                root.check();
                if (Date.now() - root.t0 < 2200)
                    return;
                const name = ["with a snapshot", "with a failed snapshot", "without snapshots (the default)"][root.round];
                const ok = root.black === 0 && (root.round !== 0 || root.shotTicks > 0);
                if (!ok)
                    root.failures += 1;
                console.log("LOCKFRAMES", name, ok ? "ok:" : "FAIL:", root.ticks, "checks,", root.black, "black,", root.shotTicks, "with the snapshot shown");
                root.view.destroy();
                root.round += 1;
                if (root.round < 3) {
                    root.startRound();
                } else {
                    console.log(root.failures === 0 ? "LOCKFRAMES OK" : "LOCKFRAMES FAILED");
                    Qt.quit();
                }
            }
        }
    }
}
