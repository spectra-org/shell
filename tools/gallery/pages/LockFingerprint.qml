import QtQuick
import Quickshell
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/modules/lock"
import "../shell/modules/wallpaper"

// The Lock page with a fingerprint reader (171, FL1 + KR1), one picture per
// state of the finger's conversation (PAM's, never run here): waiting,
// reading, a no-match with two tries left, no reader yet (retrying), too many
// tries, and the keyring step after a finger. The daemon says a reader is
// there; the page sets what PAM would have said, as LockError sets the
// password's message.
//   (states) waiting, reading, no-match, retrying, locked-out, keyring
Page {
    margin: 0

    readonly property var reader: ({
            lock_fingerprint: {
                reader: "available",
                lid_closed: false,
                finger_present: false,
                no_matches: 0
            }
        })
    readonly property var galleryStates: ({
            "waiting": reader,
            "reading": reader,
            "no-match": reader,
            "retrying": reader,
            "locked-out": reader,
            "keyring": reader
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
        if (s === "keyring") {
            Lock.keyringStep = true;
            Lock.buffer = "hunter";
        } else {
            Lock.finger.status = s;
            // One try used of three.
            Lock.finger.baseMatches = s === "no-match" ? -1 : 0;
        }
    }
    Component.onDestruction: {
        Lock.keyringStep = false;
        Lock.buffer = "";
        Lock.finger.baseMatches = 0;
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
