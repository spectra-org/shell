import Quickshell
import QtQuick
import "drift.js" as D

// Tests for the big clock's drift path. Run with run.sh (it copies
// shell/modules/clock/drift.js next to this file). Prints "DRIFT OK <n>" or
// "DRIFT FAIL ..." lines, then quits.
ShellRoot {
    Component.onCompleted: {
        let n = 0;
        let fails = 0;
        function near(name, got, want) {
            n++;
            if (Math.abs(got - want) > 1e-9) {
                fails++;
                console.log("DRIFT FAIL " + name + ": got " + got + " want " + want);
            }
        }
        function ok(name, cond) {
            n++;
            if (!cond) {
                fails++;
                console.log("DRIFT FAIL " + name);
            }
        }
        const P = D.PERIOD;
        ok("period is two hours", P === 120);
        // The centre at minute 0, the right end a quarter in, back at half.
        near("start x", D.offset(0).x, 0);
        near("start y", D.offset(0).y, 0);
        near("quarter x", D.offset(P / 4).x, 1);
        near("quarter y", D.offset(P / 4).y, 0);
        near("eighth y", D.offset(P / 8).y, 1);
        near("half x", D.offset(P / 2).x, 0);
        near("three quarters x", D.offset(3 * P / 4).x, -1);
        // Periodic, also for minutes since the epoch and negative minutes.
        for (const m of [7, 59, 1000, 29467233]) {
            near("periodic x " + m, D.offset(m + P).x, D.offset(m).x);
            near("periodic y " + m, D.offset(m + P).y, D.offset(m).y);
        }
        near("negative", D.offset(-1).x, D.offset(P - 1).x);
        // Never outside [-1, 1]; a few px a minute: each step at most 0.11
        // of the range (26 px of ±256 on a 2560 wide screen).
        let maxStep = 0;
        for (let m = 0; m < 2 * P; m++) {
            const a = D.offset(m), b = D.offset(m + 1);
            ok("in range " + m, Math.abs(a.x) <= 1 && Math.abs(a.y) <= 1);
            maxStep = Math.max(maxStep, Math.abs(b.x - a.x), Math.abs(b.y - a.y));
        }
        ok("small steps (" + maxStep + ")", maxStep <= 0.11);
        // Pixels: the range is a fraction of the room, rounded.
        const px = D.pixels(P / 4, 2560, 1440, 0.1);
        ok("pixels x", px.x === 256);
        ok("pixels y", px.y === 0);
        const off = D.pixels(P / 4, 2560, 1440, 0);
        ok("no range, centred", off.x === 0 && off.y === 0);
        console.log(fails === 0 ? "DRIFT OK " + n : "DRIFT FAIL " + fails + " of " + n);
        Qt.quit();
    }
}
