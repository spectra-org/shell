// Lock content mirror probe: the content (clock, date,
// field) comes up into place on the lock-in exactly as it goes down on the
// unlock, played backwards. For blur and push: samples the column's rise and
// opacity every ~10 ms through the lock-in (from the column's own start) and
// the unlock, prints them side by side (in at t, out at duration - t) and
// checks they match. Off-screen, no lock, no PAM. Run: tools/lock-motion-test/run.sh
import Quickshell
import QtQuick
import "shell/designs/minimal"

ShellRoot {
    Item {
        id: root

        readonly property var looks: ["blur", "push"]
        property int index: -1
        property string dir: ""
        property double t0: 0
        property var samplesIn: []
        property var samplesOut: []
        property int failures: 0
        // The column's own motion (EnterAnim / ExitAnim).
        readonly property int span: 200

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
            onInDone: root.afterIn()
            onOutDone: root.afterOut()
        }

        // Linear interpolation of `key` at time t in a sample list.
        function at(list, t, key) {
            for (let i = 1; i < list.length; i++) {
                if (list[i].t >= t) {
                    const a = list[i - 1], b = list[i];
                    const f = b.t === a.t ? 0 : (t - a.t) / (b.t - a.t);
                    return a[key] + (b[key] - a[key]) * f;
                }
            }
            return list[list.length - 1][key];
        }

        function startLook() {
            index += 1;
            if (index >= looks.length) {
                console.log(failures === 0 ? "LOCKMIRROR OK" : "LOCKMIRROR FAILED");
                Qt.quit();
                return;
            }
            motion.look = looks[index];
            motion.riseBy = motion.look === "push" ? height * 0.3 : Look.lockRise;
            desk.scale = 1;
            backdrop.opacity = 0;
            column.rise = motion.riseBy;
            column.opacity = 0;
            samplesIn = [];
            samplesOut = [];
            dir = "in";
            t0 = Date.now() + motion.columnDelay;
            motion.playIn();
        }

        function afterIn() {
            dir = "out";
            t0 = Date.now();
            motion.playOut();
        }

        function afterOut() {
            dir = "";
            compare();
            startLook();
        }

        function sample() {
            const s = {
                t: Date.now() - t0,
                rise: column.rise,
                opacity: column.opacity
            };
            if (dir === "in" && s.t >= -20)
                samplesIn.push(s);
            else if (dir === "out")
                samplesOut.push(s);
        }

        function compare() {
            const look = motion.look, by = motion.riseBy;
            let worstRise = 0, worstOp = 0;
            console.log("LOCKMIRROR", look, "riseBy", by.toFixed(0), "px, column starts", motion.columnDelay, "ms into the lock-in");
            for (let t = 0; t <= span; t += 25) {
                const ri = at(samplesIn, t, "rise"), oi = at(samplesIn, t, "opacity");
                const ro = at(samplesOut, span - t, "rise"), oo = at(samplesOut, span - t, "opacity");
                worstRise = Math.max(worstRise, Math.abs(ri - ro));
                worstOp = Math.max(worstOp, Math.abs(oi - oo));
                console.log("LOCKMIRROR", look, "in +" + t + " ms: y", ri.toFixed(1), "opacity", oi.toFixed(2), "| out +" + (span - t) + " ms: y", ro.toFixed(1), "opacity", oo.toFixed(2));
            }
            // Timer jitter allowance: 15% of the distance, 0.15 opacity.
            const ok = worstRise <= by * 0.15 && worstOp <= 0.15 && Math.abs(column.rise - by) < 0.01 && column.opacity < 0.01;
            if (!ok)
                failures += 1;
            console.log("LOCKMIRROR", look, ok ? "mirrors" : "DOES NOT MIRROR", "(worst y", worstRise.toFixed(1), "px, opacity", worstOp.toFixed(2) + ")");
        }

        Timer {
            interval: 10
            repeat: true
            running: true
            onTriggered: root.sample()
        }

        Component.onCompleted: startLook()
    }
}
