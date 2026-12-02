//@ pragma UseQApplication
import Quickshell
import QtQuick
import QtTest
import "music/designs/minimal/music/accounts"
import "vault/designs/minimal/vault/accounts"
import "vault/modules/vault"

ShellRoot {
    id: root
    function log(s) {
        console.log("PROBE " + s);
    }
    function walk(item, pred, out) {
        for (let k = 0; k < item.children.length; k++) {
            const c = item.children[k];
            if (pred(c))
                out.push(c);
            walk(c, pred, out);
        }
        return out;
    }
    function focused(add) {
        const f = walk(add, c => c.input !== undefined, []).find(c => c.activeFocus);
        return f ? (f.placeholder || "field") : (add.activeFocus ? "steps" : "none");
    }
    property int phase: 0
    property bool cancelled: false
    property var fin: null
    FloatingWindow {
        id: win
        implicitWidth: 900
        implicitHeight: 700
        visible: true
        Loader {
            id: ld
            anchors.fill: parent
            focus: true
            sourceComponent: music
        }
        TestEvent {
            id: ev
        }
    }
    Component {
        id: music
        MusicAccountAdd {
            onCancelled: root.cancelled = true
        }
    }
    Component {
        id: vault
        VaultAccountAdd {
            onCancelled: root.cancelled = true
            onFinished: (n, p) => root.fin = [n, p]
        }
    }
    function key(k) {
        ev.keyClick(k, 0, -1);
    }
    Timer {
        interval: 300
        running: true
        repeat: true
        onTriggered: {
            const a = ld.item;
            switch (root.phase++) {
            case 0:
                log("music start step=" + a.step + " focus=" + focused(a));
                key(Qt.Key_Return);
                break;
            case 1:
                log("Enter on kind -> step=" + a.step + " focus=" + focused(a));
                walk(a, c => c.input !== undefined, [])[0].text = "https://x.example";
                key(Qt.Key_Return);
                break;
            case 2:
                log("Enter in url -> focus=" + focused(a));
                key(Qt.Key_Return);
                break;
            case 3:
                log("Enter in name -> focus=" + focused(a));
                key(Qt.Key_Return);
                key(Qt.Key_Return);
                break;
            case 4:
                log("Enter x2 (user, password) -> focus=" + focused(a) + " tested=" + (a.testedKey !== "") + " testThenNext=" + a.testThenNext + " step=" + a.step);
                key(Qt.Key_Escape);
                break;
            case 5:
                log("Esc -> step=" + a.step);
                key(Qt.Key_Escape);
                break;
            case 6:
                log("Esc -> cancelled=" + root.cancelled);
                root.cancelled = false;
                ld.sourceComponent = null;
                ld.sourceComponent = music;
                break;
            case 7:
                {
                    const tiles = walk(a, c => c.kind === "audiobookshelf" && c.title !== undefined, []);
                    tiles[0].clicked();
                    break;
                }
            case 8:
                log("click Audiobookshelf tile -> step=" + a.step + " kind=" + a.kind + " focus=" + focused(a));
                a.skipTest = true;
                key(Qt.Key_Return);
                key(Qt.Key_Return);
                break;
            case 9:
                log("skip test, Enter x2 -> step=" + a.step + " focus=" + focused(a));
                walk(a, c => c.options !== undefined && c.picked !== undefined, [])[0].picked(1);
                break;
            case 10:
                log("pick token -> focus=" + focused(a));
                ld.sourceComponent = vault;
                break;
            case 11:
                log("vault start step=" + a.step + " focus=" + focused(a));
                walk(a, c => c.kind === "self" && c.title !== undefined, [])[0].clicked();
                break;
            case 12:
                log("click Self-hosted -> step=" + a.step + " focus=" + focused(a));
                walk(a, c => c.kind === "bitwarden.eu" && c.title !== undefined, [])[0].clicked();
                break;
            case 13:
                log("click bitwarden.eu -> step=" + a.step + " server=" + a.server + " focus=" + focused(a));
                key(Qt.Key_Return);
                break;
            case 14:
                log("Enter in email -> focus=" + focused(a));
                VaultAccounts.fake = {
                    accounts: [],
                    signin: {
                        account: "personal",
                        step: "code",
                        code_kind: "totp"
                    }
                };
                a.step = 3;
                break;
            case 15:
                {
                    log("vault step 3 focus=" + focused(a));
                    const f = walk(a, c => c.input !== undefined && c.visible, [])[0];
                    f.text = "12345";
                    log("5 digits busy=" + a.busy);
                    f.text = "123 456";
                    log("6 digits busy=" + a.busy + " field='" + f.text + "'");
                    break;
                }
            case 16:
                a.busy = false;
                a.step = 4;
                break;
            case 17:
                log("vault step 4 focus=" + focused(a));
                key(Qt.Key_Escape);
                break;
            case 18:
                log("Esc on Done -> finished=" + JSON.stringify(root.fin));
                break;
            default:
                log("done");
                Qt.quit();
            }
        }
    }
}
