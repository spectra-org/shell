import Quickshell
import QtQuick
import "core"
import "platform"
import "modules/privacy/mic.js" as Mic
import "privacy-changes.js" as Changes

// Tests for the privacy entry (049): which input streams count as the
// microphone and their icon ids (mic.js), the starts and stops the node
// sends (changes.js), and that a glyph of the `privacy` view shows as soon
// as privacy@1 changes while the entry sits hidden in a bar slot (BarContent
// hides an empty entry; a glyph's `visible` then reads false). Run with
// run.sh (it copies this into a copy of the shell). Prints
// "PRIVACY OK <n>" or "PRIVACY FAIL ..." lines.
ShellRoot {
    id: root

    property int n: 0
    property int fails: 0
    property var apps: []
    property var camera: []

    function eq(name, got, want): void {
        n++;
        const g = JSON.stringify(got), w = JSON.stringify(want);
        if (g !== w) {
            fails++;
            console.log("PRIVACY FAIL " + name + ": got " + g + " want " + w);
        }
    }

    function stream(name, props): var {
        return {
            name: name,
            description: "",
            props: props
        };
    }

    function micTests(): void {
        // Properties come only once the node is tracked: not known yet is
        // not counted (a level meter would flash the chip).
        eq("untracked stream", Mic.recording(stream("pw-record", {})), false);
        eq("plain capture", Mic.recording(stream("pw-record", {
            "media.class": "Stream/Input/Audio"
        })), true);
        eq("output capture", Mic.recording(stream("cava", {
            "stream.capture.sink": "true"
        })), false);
        eq("monitor", Mic.recording(stream("viz", {
            "stream.monitor": "true"
        })), false);
        eq("peak meter", Mic.recording(stream("pavucontrol", {
            "media.name": "Peak detect"
        })), false);
        // An emulator opens a capture stream at start and leaves its link
        // paused: it holds the mic without recording.
        const held = stream("qemu-system-x86_64", {
            "application.name": "qemu-system-x86_64"
        });
        held.active = false;
        eq("held, not recording", Mic.recording(held), false);
        held.active = true;
        eq("held, now recording", Mic.recording(held), true);
        eq("apps", Mic.apps([stream("a", {
                "application.name": "Firefox"
            }), stream("b", {
                "application.name": "Firefox"
            }), stream("c", {}), stream("vesktop", {
                "media.name": "x"
            })]), ["Firefox", "vesktop"]);
        eq("app ids", Mic.appIds([stream("a", {
                "application.name": "Firefox",
                "application.process.binary": "firefox"
            }), stream("b", {
                "application.name": "Vesktop",
                "pipewire.access.portal.app_id": "dev.vencord.Vesktop",
                "application.process.binary": "electron"
            }), stream("c", {
                "application.name": "NoId"
            }), stream("cava", {
                "application.name": "cava",
                "stream.capture.sink": "true",
                "application.process.binary": "cava"
            })]), {
            "Firefox": "firefox",
            "Vesktop": "dev.vencord.Vesktop"
        });
        eq("names", [Mic.names([]), Mic.names(["A"]), Mic.names(["A", "B"]), Mic.names(["A", "B", "C"])], ["", "A", "A and B", "A, B and C"]);
    }

    function changesTests(): void {
        const s = (sharing, mic, camera) => ({
                    sharing: sharing,
                    micApps: mic,
                    cameraApps: camera
                });
        eq("first state: nothing", Changes.diff(null, s(true, ["A"], [])), []);
        eq("share starts, mic app comes", Changes.diff(s(false, [], []), s(true, ["A"], [])), [
            {
                on: true,
                what: "share",
                apps: []
            },
            {
                on: true,
                what: "mic",
                apps: ["A"]
            }
        ]);
        eq("camera app goes", Changes.diff(s(false, [], ["zoom"]), s(false, [], [])), [
            {
                on: false,
                what: "camera",
                apps: ["zoom"]
            }
        ]);
    }

    // privacy@1 as the view sees it, pinned.
    function pin(): void {
        Router.pinned = {
            "privacy@1": {
                sharing: false,
                shown: false,
                hidden: [],
                micApps: root.apps,
                micBlocked: false,
                cameraApps: root.camera,
                marks: []
            }
        };
    }
    onAppsChanged: pin()
    onCameraChanged: pin()

    // BarContent's slot: hidden while its entry is empty.
    Item {
        ViewSlot {
            id: slot
            view: "privacy"
            slot: "bar"
            visible: !empty
        }
    }

    function shown(): var {
        return [slot.visible, slot.item.micGlyph.visible, slot.item.cameraGlyph.visible];
    }

    property int step: 0
    Timer {
        interval: 100
        running: true
        repeat: true
        onTriggered: {
            root.step++;
            if (root.step === 1) {
                root.pin();
            } else if (root.step === 2) {
                root.micTests();
                root.changesTests();
                root.eq("idle", root.shown(), [false, false, false]);
                root.apps = ["pw-record"];
            } else if (root.step === 3) {
                root.eq("mic starts while hidden", root.shown(), [true, true, false]);
                root.apps = [];
            } else if (root.step === 4) {
                root.eq("mic stops", root.shown(), [false, false, false]);
                root.camera = ["zoom"];
            } else if (root.step === 5) {
                root.eq("camera starts while hidden", root.shown(), [true, false, true]);
                root.camera = [];
                root.apps = ["again"];
            } else if (root.step === 6) {
                root.eq("mic again", root.shown(), [true, true, false]);
                console.log(root.fails === 0 ? "PRIVACY OK " + root.n : "PRIVACY FAILED " + root.fails + "/" + root.n);
                Qt.quit();
            }
        }
    }
}
