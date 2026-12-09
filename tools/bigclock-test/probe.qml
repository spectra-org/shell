// The big clock keeps its place whatever the other layers reserve: on each
// output a fake dock reserves 0, 384 and 0 px at the right edge; the
// clock's window must stay the whole output and its face where it was,
// while a control window that keeps out of the zone shrinks by 384 px.
import Quickshell
import Quickshell.Wayland
import QtQuick
import "shell/core"
import "shell/designs/minimal"

ShellRoot {
    id: root

    property int failures: 0
    readonly property var zones: [0, 384, 0]
    property int step: -1
    // screen name -> the face's rect at the first step
    property var first: ({})

    function expect(what, ok) {
        if (!ok)
            failures += 1;
        console.log("CLOCKTEST", ok ? "ok:" : "FAIL:", what);
    }

    Variants {
        id: screens
        model: Quickshell.screens

        Scope {
            id: one
            required property var modelData

            readonly property alias clock: clock
            readonly property alias control: control

            // A dock on the right edge, reserving `zone`.
            PanelWindow {
                id: dock
                screen: one.modelData
                anchors {
                    right: true
                    top: true
                    bottom: true
                }
                implicitWidth: 384
                exclusiveZone: root.step >= 0 ? root.zones[root.step] : 0
                WlrLayershell.layer: WlrLayer.Top
                color: "transparent"
            }

            // Keeps out of the reserved space, as a window or widget does.
            PanelWindow {
                id: control
                screen: one.modelData
                anchors {
                    left: true
                    right: true
                    top: true
                    bottom: true
                }
                exclusiveZone: 0
                WlrLayershell.layer: WlrLayer.Bottom
                color: "transparent"
                mask: Region {}
            }

            BigClockWidget {
                id: clock
                screen: one.modelData
                available: true
            }
        }
    }

    function check(): void {
        const zone = zones[step];
        for (let i = 0; i < screens.instances.length; i++) {
            const s = screens.instances[i];
            const name = s.modelData.name;
            const w = s.modelData.width, h = s.modelData.height;
            const c = s.clock;
            const box = c.card;
            const r = [Math.round(box.x * 100) / 100, Math.round(box.y * 100) / 100, Math.round(box.width), Math.round(box.height)];
            console.log("CLOCKTEST", name, w + "x" + h, "zone", zone, "window", c.width + "x" + c.height, "face", JSON.stringify(r), "control", s.control.width + "x" + s.control.height);
            expect(name + " zone " + zone + ": the clock is shown", c.visible);
            expect(name + " zone " + zone + ": the window is the whole output", c.width === w && c.height === h);
            expect(name + " zone " + zone + ": the control keeps out of the zone", s.control.width === w - zone);
            if (step === 0)
                first[name] = JSON.stringify(r);
            else
                expect(name + " zone " + zone + ": the face is where it was", first[name] === JSON.stringify(r));
        }
    }

    Timer {
        interval: 1200
        running: true
        repeat: true
        onTriggered: {
            if (root.step >= 0)
                root.check();
            if (root.step + 1 < root.zones.length) {
                root.step += 1;
                return;
            }
            stop();
            console.log("CLOCKTEST", root.failures === 0 ? "OK" : "FAILED " + root.failures);
            Qt.quit();
        }
    }
}
