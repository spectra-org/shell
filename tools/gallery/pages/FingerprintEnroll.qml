import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/modules/settings"
import "../shell/designs/minimal/panels"
import "../shell/designs/minimal/settings"

// Settings › Fingerprints (171 FE1 + FH1, 178), one picture per state of
// state.fingerprint (the daemon's; fprintd is never asked here): the
// list, its remove confirm, no fingers, the picker; the scan at its start, a
// passed stage, a retry hint, done; and the pages when it can't enroll.
// The picker and the confirm are the page's own (set on it).
//   (states) list, pick, remove, empty, start, stage, hint, done,
//   duplicate, failed, no-reader, no-fprintd, permission, busy, full
Page {
    margin: 0

    readonly property real dec2: new Date(2026, 11, 2).getTime() / 1000
    readonly property var base: ({
            enable: true,
            open: 0,
            open_finger: null,
            rev: 1,
            reader: "ready",
            device: "Synaptics Prometheus",
            scan_type: "press",
            fingers: [
                {
                    finger: "right-index-finger",
                    added: dec2
                },
                {
                    finger: "right-thumb",
                    added: dec2
                }
            ],
            enroll: null,
            error: null,
            working: false
        })
    function st(o: var): var {
        return {
            fingerprint: Object.assign({}, base, o)
        };
    }
    function scan(finger: string, stage: int, hint: string, hints: int, done: bool): var {
        return {
            finger: finger,
            stage: stage,
            stages: 12,
            hint: hint,
            hints: hints,
            done: done
        };
    }
    readonly property var galleryStates: ({
            "list": st({}),
            "pick": st({}),
            "remove": st({}),
            "empty": st({
                fingers: []
            }),
            "start": st({
                enroll: scan("right-index-finger", 0, "", 0, false)
            }),
            "stage": st({
                enroll: scan("right-index-finger", 5, "stage-passed", 5, false)
            }),
            "hint": st({
                enroll: scan("right-index-finger", 5, "finger-not-centered", 6, false)
            }),
            "done": st({
                enroll: scan("right-index-finger", 12, "completed", 13, true)
            }),
            "duplicate": st({
                enroll: scan("left-index-finger", 0, "duplicate", 3, false),
                error: "duplicate"
            }),
            "failed": st({
                enroll: scan("left-index-finger", 4, "failed", 5, false),
                error: "failed"
            }),
            "no-reader": st({
                reader: "none",
                device: "",
                fingers: []
            }),
            "no-fprintd": st({
                reader: "no-fprintd",
                device: "",
                fingers: []
            }),
            "permission": st({
                enroll: scan("left-index-finger", 0, "", 0, false),
                error: "permission"
            }),
            "busy": st({
                enroll: scan("left-index-finger", 0, "", 0, false),
                error: "busy"
            }),
            "full": st({
                error: "data-full"
            })
        })

    Component.onCompleted: Qt.callLater(() => {
        Settings.show("fingerprints");
        Qt.callLater(() => {
            const p = view.pageItem;
            if (Cells.variant === "pick")
                p.adding = true;
            if (Cells.variant === "remove")
                p.confirming = "right-thumb";
        });
    })
    Component.onDestruction: Settings.close()

    SettingsFacts {}

    Rectangle {
        width: PanelLook.window.width
        height: PanelLook.window.height
        color: Look.surfaceColor("normal")
        Component.onCompleted: Cells.add(Cells.variant, this)

        SettingsView {
            id: view
            anchors.fill: parent
        }
    }
}
