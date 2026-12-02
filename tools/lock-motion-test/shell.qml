// Lock motion probe: plays LockMotion's blur and push, in and out, on
// stand-in items, prints the animated values every 100 ms and checks where
// each ends. Off-screen, no lock, no PAM. Run: tools/lock-motion-test/run.sh
import Quickshell
import QtQuick
import "shell/designs/minimal"

ShellRoot {
    Item {
        id: root

        property double t0: 0
        property string phase: ""
        readonly property var steps: ["blur in", "blur out", "push in", "push out"]
        property int step: -1
        property int failures: 0

        width: 1280
        height: 720

        Item {
            id: desk
            property real blur: 0
            property real dim: 0
            property real radius: 0
        }
        Item {
            id: backdrop
            opacity: 0
        }
        Item {
            id: column
            property real rise: 0
            opacity: 0
        }

        LockMotion {
            id: motion
            desk: desk
            backdrop: backdrop
            column: column
        }

        function near(a, b) {
            return Math.abs(a - b) < 0.01;
        }

        // Where each phase must end: [desk scale, blur, dim, backdrop, column rise, column opacity].
        function expect(look, dir) {
            if (dir === "in")
                return look === "push" ? [0.88, 0.4, 0.55, 1, 0, 1] : [1, 1, 0.4, 1, 0, 1];
            return [1, 0, 0, 0, motion.riseBy, 0];
        }

        function check() {
            const [look, dir] = phase.split(" ");
            const want = expect(look, dir);
            const got = [desk.scale, desk.blur, desk.dim, backdrop.opacity, column.rise, column.opacity];
            const ok = want.every((w, i) => near(w, got[i]));
            if (!ok)
                failures += 1;
            console.log("LOCKMOTION", phase, ok ? "ends right" : "ENDS WRONG", "after", Date.now() - t0, "ms:", got.map(v => v.toFixed(2)).join(" "));
        }

        function next() {
            if (step >= 0)
                check();
            step += 1;
            if (step >= steps.length) {
                console.log(failures === 0 ? "LOCKMOTION OK" : "LOCKMOTION FAILED");
                Qt.quit();
                return;
            }
            const [look, dir] = steps[step].split(" ");
            motion.look = look;
            motion.riseBy = look === "push" ? height * 0.3 : Look.lockRise;
            if (dir === "in") {
                desk.scale = 1;
                desk.blur = 0;
                desk.dim = 0;
                desk.radius = 0;
                backdrop.opacity = 0;
                column.rise = motion.riseBy;
                column.opacity = 0;
            }
            phase = steps[step];
            t0 = Date.now();
            if (dir === "in")
                motion.playIn();
            else
                motion.playOut();
        }

        Timer {
            interval: 100
            repeat: true
            running: true
            onTriggered: {
                if (root.step < 0 || !motion.running) {
                    root.next();
                    return;
                }
                const f = v => v.toFixed(2);
                console.log("LOCKMOTION", root.phase, Date.now() - root.t0, "ms: desk scale", f(desk.scale), "blur", f(desk.blur), "dim", f(desk.dim), "radius", f(desk.radius), "| backdrop", f(backdrop.opacity), "| column rise", f(column.rise), "opacity", f(column.opacity));
            }
        }
    }
}
