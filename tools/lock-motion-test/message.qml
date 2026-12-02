// Lock message probe: the split layout's clock, date, password field and
// message slot keep their place and size whatever the message shows:
// nothing, short, long (a PAM lockout text: two lines, the countdown
// whole), longer (elided after the second line), and while checking.
// Off-screen, no lock, no PAM. Run: tools/lock-motion-test/run.sh
import Quickshell
import QtQuick
import "shell/designs/minimal"
import "shell/modules/lock"

ShellRoot {
    FloatingWindow {
        id: root

        // [name, message, busy, lines shown, elided]
        readonly property var states: [["idle", "", false, 1, false], ["checking", "", true, 1, false], ["wrong", "Wrong password", false, 1, false], ["many", "Too many attempts", false, 1, false], ["long", "The account is locked due to 3 failed logins. (9 minutes 58 seconds left to unlock)", false, 2, false], ["longer", "The account is locked due to 3 failed logins. (9 minutes 58 seconds left to unlock) Ask an administrator to unlock the account sooner, or wait until the time is up and try again.", false, 2, true], ["idle again", "", false, 2, true]]
        property int step: -1
        property string first: ""
        property int failures: 0

        implicitWidth: 1920
        implicitHeight: 1080
        color: "transparent"

        LockSplitLayout {
            id: layout
            anchors.fill: parent
            entries: ["clock", "date", "password"]
            dashOpen: false
        }

        function box(target) {
            const p = target.mapToItem(null, 0, 0);
            return [Math.round(p.x * 10) / 10, Math.round(p.y * 10) / 10, Math.round(target.width), Math.round(target.height)];
        }

        // [x, y, width, height] of the clock, the date, the field and the
        // message slot.
        function geometry() {
            const out = {};
            for (const c of layout.mover.children) {
                if (c.name === undefined || c.item === null)
                    continue;
                if (c.name === "password") {
                    out.field = box(c.item.children[0]);
                    out.slot = box(c.item.children[1]);
                } else {
                    out[c.name] = box(c);
                }
            }
            return JSON.stringify(out);
        }

        // The message's text (slot > row > icon, label).
        function line() {
            for (const c of layout.mover.children)
                if (c.name === "password" && c.item !== null)
                    return c.item.children[1].children[0].children[1];
            return null;
        }

        Timer {
            interval: 400
            repeat: true
            running: true
            onTriggered: {
                if (root.step >= 0) {
                    const g = root.geometry();
                    const s = root.states[root.step];
                    const name = s[0];
                    const l = root.line();
                    console.log("LOCKMSG " + name + ": " + g + " lines " + l.lineCount + (l.truncated ? " elided" : ""));
                    if (l.lineCount !== s[3] || l.truncated !== s[4]) {
                        console.log("LOCKMSG FAIL " + name + ": want " + s[3] + " lines" + (s[4] ? " elided" : ""));
                        root.failures++;
                    }
                    if (root.first === "")
                        root.first = g;
                    else if (g !== root.first) {
                        console.log("LOCKMSG FAIL " + name + ": moved");
                        root.failures++;
                    }
                }
                root.step++;
                if (root.step >= root.states.length) {
                    console.log(root.failures === 0 ? "LOCKMSG OK" : "LOCKMSG FAILED");
                    running = false;
                    Qt.quit();
                    return;
                }
                const s = root.states[root.step];
                Lock.message = s[1];
                Lock.busy = s[2];
            }
        }
    }
}
