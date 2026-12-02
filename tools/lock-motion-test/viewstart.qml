// Lock content start probe, off-screen: no frame may
// show the content (clock, date, field) at rest before the lock-in moves it.
// Two surfaces, as a session lock makes them: both are created reporting the
// primary screen (DP-1) and no size; then (before the first frame, or 50 ms
// later, after the lock-in began) one learns it is the input monitor (DP-2),
// the other stays a non-input one. Checked at creation and at every frame
// (every 10 ms where no frames come):
//   - before the lock-in starts: content opacity 0;
//   - input surface, once known: opacity and y move together from riseBy
//     below (opacity = 1 - y / riseBy), never shown in place first;
//   - before that, and on the other surface: content in place, no brighter
//     than the backdrop.
// For blur and push. Prints the content's y and opacity per frame.
import Quickshell
import QtQuick
import "shell/core"
import "shell/modules/lock"
import "shell/designs/minimal"

ShellRoot {
    id: shell

    // [look, ms after creation the main surface learns its screen (0: before the first frame)]
    readonly property var steps: [["blur", 0], ["blur", 50], ["push", 0], ["push", 50]]
    property int index: -1
    property int failures: 0
    property double t0: 0
    property var surfaces: []
    readonly property string label: index >= 0 && index < steps.length ? steps[index][0] + " (screen at " + steps[index][1] + " ms)" : ""

    Component {
        id: surfaceComp

        FloatingWindow {
            id: win

            property string role: ""
            property alias view: view
            property int frame: 0
            property bool started: false
            property int printed: 0
            property int bad: 0

            implicitWidth: 1280
            implicitHeight: 720
            color: "transparent"

            LockView {
                id: view
                screenName: "DP-1"
                width: 0
                height: 0
            }

            function sample(when) {
                const v = view;
                const op = v.contentOpacity;
                if (!started && !v.waiting) {
                    started = true;
                    console.log("LOCKSTART", shell.label, role, "lock-in starts at", Date.now() - shell.t0, "ms,", when, "| input", v.input, "content y", v.contentY.toFixed(1), "opacity", op.toFixed(2));
                }
                let problem = "";
                if (!started && op > 0.001)
                    problem = "shows before the lock-in";
                else if (started && v.input && v.riseBy > 0 && Math.abs(op - (1 - v.contentY / v.riseBy)) > 0.05)
                    problem = "not on its rise (opacity " + op.toFixed(2) + " at y " + v.contentY.toFixed(1) + ")";
                else if (started && !v.input && (Math.abs(v.contentY) > 0.01 || op > v.backdropOpacity + 0.001))
                    problem = "off its place or brighter than the backdrop";
                if (problem !== "") {
                    bad += 1;
                    console.log("LOCKSTART", shell.label, role, "FAIL at", when + ":", problem);
                }
                if (printed < 30 && (when === "created" || frame <= 3 || frame % 4 === 0)) {
                    printed += 1;
                    console.log("LOCKSTART", shell.label, role, when, "+" + (Date.now() - shell.t0), "ms", started ? "moving" : "waiting", "| input", v.input, "content y", v.contentY.toFixed(1), "opacity", op.toFixed(2), "backdrop", v.backdropOpacity.toFixed(2));
                }
            }

            Connections {
                target: view.Window.window

                function onFrameSwapped() {
                    win.sample("frame " + win.frame);
                    win.frame += 1;
                }
            }
        }
    }

    function assignScreens() {
        for (const s of surfaces) {
            if (s.role === "main")
                s.view.screenName = "DP-2";
            s.view.width = 1280;
            s.view.height = 720;
            s.sample("screen assigned");
            console.log("LOCKSTART", label, s.role, "screen now", s.view.screenName, "input", s.view.input, "after", s.frame, "frames");
        }
    }

    function startStep() {
        for (const s of surfaces)
            s.destroy();
        surfaces = [];
        Lock.release();
        index += 1;
        if (index >= steps.length) {
            console.log(failures === 0 ? "LOCKSTART OK" : "LOCKSTART FAILED");
            Qt.quit();
            return;
        }
        Daemon.state = {
            lock: {
                enable: true,
                entries: ["clock", "date", "password"],
                input: "main",
                input_monitors: ["DP-2"],
                animation: true,
                lock_from: "desktop",
                unlock_to: "desktop",
                animation_look: steps[index][0],
                layout: "split"
            }
        };
        Lock.lock();
        t0 = Date.now();
        const list = [];
        for (const role of ["main", "other"]) {
            const s = surfaceComp.createObject(shell, {
                role: role
            });
            s.sample("created");
            list.push(s);
        }
        surfaces = list;
        if (steps[index][1] === 0)
            assignScreens();
        else
            assign.restart();
        finish.restart();
    }

    Timer {
        id: assign
        interval: 50
        onTriggered: shell.assignScreens()
    }

    // Where no frames come (no window rendering) the timer stands in.
    Timer {
        interval: 10
        repeat: true
        running: true
        onTriggered: {
            for (const s of shell.surfaces) {
                if (s.frame === 0)
                    s.sample("tick");
            }
        }
    }

    Timer {
        id: finish
        interval: 2600
        onTriggered: {
            for (const s of shell.surfaces) {
                const v = s.view;
                const ok = s.bad === 0 && s.started && Math.abs(v.contentY) < 0.01 && v.contentOpacity > 0.99;
                if (!ok)
                    shell.failures += 1;
                console.log("LOCKSTART", shell.label, s.role, ok ? "ok:" : "FAIL:", s.frame, "frames,", s.bad, "bad, ends at y", v.contentY.toFixed(1), "opacity", v.contentOpacity.toFixed(2));
            }
            shell.startStep();
        }
    }

    Component.onCompleted: startStep()
}
