import Quickshell
import QtQuick
import "volumeSteps.js" as K

// Tests for the volume keys. Run with run.sh (it copies
// nodes/audio/volumeSteps.js next to this file). Prints "SHORTCUTS OK <n>"
// or "SHORTCUTS FAIL ..." lines, then quits.
ShellRoot {
    Component.onCompleted: {
        let n = 0;
        let fails = 0;
        function eq(name, got, want) {
            n++;
            const g = JSON.stringify(got), w = JSON.stringify(want);
            if (g !== w) {
                fails++;
                console.log("SHORTCUTS FAIL " + name + ": got " + g + " want " + w);
            }
        }

        // A fake output's volume, stepped as the Audio singleton does.
        eq("up", K.stepped(0.5, 1, 0.05, 1), 0.55);
        eq("down", K.stepped(0.5, -1, 0.05, 1), 0.45);
        eq("no drift", K.stepped(K.stepped(0.1, 1, 0.05, 1), 1, 0.05, 1), 0.2);
        eq("clamped at max", K.stepped(0.98, 1, 0.05, 1), 1);
        eq("above 1 with max 1.5", K.stepped(1.0, 1, 0.1, 1.5), 1.1);
        eq("over max drops to max", K.stepped(1.4, 1, 0.05, 1), 1);
        eq("clamped at 0", K.stepped(0.02, -1, 0.05, 1), 0);
        eq("bad step: 0.05", K.stepped(0.5, 1, 0, 1), 0.55);
        eq("bad max: 1", K.stepped(0.99, 1, 0.05, undefined), 1);
        eq("unknown volume: from 0", K.stepped(undefined, 1, 0.05, 1), 0.05);

        console.log(fails === 0 ? "SHORTCUTS OK " + n : "SHORTCUTS FAILED " + fails + "/" + n);
        Qt.quit();
    }
}
