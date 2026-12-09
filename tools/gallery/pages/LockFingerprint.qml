import QtQuick
import Quickshell
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/modules/lock"
import "../shell/modules/wallpaper"

// The Lock page with a fingerprint reader (171), one picture per state of
// the finger's conversation (PAM's, never run here): waiting, no match,
// locked out (too many no-matches), unavailable and idle. The daemon says
// a reader is there; the page sets what PAM would have said, as LockError
// sets the password's message. The plain hint stands in until mockup FL.
//   (states) waiting, no-match, locked-out, unavailable, idle
Page {
    margin: 0

    readonly property var galleryStates: ({
            "waiting": {
                lock_fingerprint: {
                    reader: "available",
                    lid_closed: false
                }
            },
            "no-match": {
                lock_fingerprint: {
                    reader: "available",
                    lid_closed: false
                }
            },
            "locked-out": {
                lock_fingerprint: {
                    reader: "available",
                    lid_closed: false
                }
            },
            "unavailable": {
                lock_fingerprint: {
                    reader: "unavailable",
                    lid_closed: false
                }
            },
            "idle": {
                lock_fingerprint: {
                    reader: "available",
                    lid_closed: true
                }
            }
        })

    Component.onCompleted: {
        Wallpaper.current = {
            "DP-1": {
                path: Quickshell.shellDir + "/icons/covers/c2.png",
                fit: "cover",
                present: true
            }
        };
        const s = Cells.variant;
        if (s === "waiting" || s === "no-match" || s === "locked-out")
            Lock.finger.status = s;
        Lock.finger.message = s === "no-match" ? "Failed to match fingerprint" : s === "waiting" ? "Place your finger on the fingerprint reader" : "";
    }
    Component.onDestruction: {
        Lock.finger.message = "";
        Lock.finger.sync();
    }

    LockView {
        id: view
        width: 1920
        height: 1080
        screenName: "DP-1"
        Component.onCompleted: {
            view.showFull();
            Cells.add(Cells.variant, view);
        }
    }
}
