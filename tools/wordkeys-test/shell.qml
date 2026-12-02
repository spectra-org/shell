//@ pragma UseQApplication
import Quickshell
import QtQuick
import QtTest
import "shell/core"
import "shell/modules/lock"
import "shell/designs/minimal"
import "shell/designs/minimal/blocks"
import "vault/designs/minimal/vault/sheets"

// Ctrl+Backspace / Ctrl+Delete on the shared Field, a password Field, the
// vault's SecretField and the lock view. Prints "WORDKEYS OK <n>" or FAIL lines.
ShellRoot {
    id: root

    property int n: 0
    property int fails: 0
    function eq(name, got, want) {
        n++;
        if (got !== want) {
            fails++;
            console.log("WORDKEYS FAIL " + name + ": got " + JSON.stringify(got) + " want " + JSON.stringify(want));
        }
    }
    function key(k, m) {
        ev.keyClick(k, m ?? 0, -1);
    }
    function setup(f, text, pos) {
        f.input.forceActiveFocus();
        f.input.text = text;
        f.input.cursorPosition = pos === undefined ? text.length : pos;
    }

    FloatingWindow {
        id: win
        implicitWidth: 800
        implicitHeight: 500
        visible: true
        TestEvent {
            id: ev
        }
        Column {
            Field {
                id: plain
            }
            Field {
                id: pw
                password: true
            }
            SecretField {
                id: secret
            }
        }
        LockView {
            id: view
            screenName: "DP-1"
            width: 100
            height: 100
        }
    }

    Timer {
        interval: 400
        running: true
        onTriggered: {
            const C = Qt.ControlModifier;
            setup(plain, "hello big world");
            key(Qt.Key_Backspace, C);
            root.eq("plain ctrl+bs", plain.text, "hello big ");
            key(Qt.Key_Backspace, C);
            root.eq("plain ctrl+bs again", plain.text, "hello ");
            key(Qt.Key_Backspace, C);
            key(Qt.Key_Backspace, C);
            root.eq("plain at start", plain.text, "");
            setup(plain, "one two three", 4);
            key(Qt.Key_Delete, C);
            root.eq("plain ctrl+del", plain.text, "one  three");
            setup(plain, "one two");
            key(Qt.Key_Backspace);
            root.eq("plain bs is one char", plain.text, "one tw");
            plain.input.selectAll();
            key(Qt.Key_Backspace, C);
            root.eq("selection deleted", plain.text, "");

            setup(pw, "hunter2 pass");
            key(Qt.Key_Backspace, C);
            root.eq("password field cleared", pw.text, "");
            setup(secret, "hunter2 pass");
            key(Qt.Key_Backspace, C);
            root.eq("secret field cleared", secret.input.text, "");

            view.forceActiveFocus();
            Lock.type("abc def");
            key(Qt.Key_Backspace);
            root.eq("lock bs", Lock.buffer, "abc de");
            key(Qt.Key_Backspace, C);
            root.eq("lock ctrl+bs clears", Lock.buffer, "");

            console.log(root.fails === 0 ? "WORDKEYS OK " + root.n : "WORDKEYS FAILED " + root.fails + "/" + root.n);
            Qt.quit();
        }
    }
}
