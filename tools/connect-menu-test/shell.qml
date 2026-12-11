import Quickshell
import QtQuick
import "shell/modules/connect"
import "shell/modules/connect/connect.js" as P
import "shell/designs/minimal/connect"

// The connect menu's selection (175): P.openOn, and the real
// ConnectPopoutContent opening, clicked and keyed. Run with run.sh. Prints
// "CONNECTMENU OK <n>" or "CONNECTMENU FAIL ..." lines.
ShellRoot {
    id: root

    property int n: 0
    property int fails: 0

    function eq(name, got, want) {
        n++;
        const g = JSON.stringify(got), w = JSON.stringify(want);
        if (g !== w) {
            fails++;
            console.log("CONNECTMENU FAIL " + name + ": got " + g + " want " + w);
        }
    }

    function dev(id, name, reachable, named) {
        return {
            id: id,
            name: name,
            kind: "phone",
            reachable: reachable,
            paired: true,
            listed: true,
            named: named,
            pairing: "none",
            battery: null,
            can: {
                ping: reachable
            },
            has: {
                ping: true
            }
        };
    }

    // As the daemon sends them for `devices = ["Pixel 8", "Work laptop", "*"]`:
    // the named ones first in that order, then the rest by name.
    function info(ds) {
        return {
            enable: true,
            available: true,
            away: "show",
            max_rows: 6,
            devices: ds
        };
    }

    // A stand-in for the bar's BarPopoutState.
    QtObject {
        id: popout
        property int serial: 0
        function close(): void {
        }
    }

    Component {
        id: menu
        ConnectPopoutContent {
            controller: popout
            pinned: true
            now: 0
        }
    }

    // The menu's device rows, in order.
    function rows(item) {
        const out = [];
        const walk = o => {
            for (const c of o.children ?? []) {
                if (c.device !== undefined && c.chosen !== undefined && c.now !== undefined && c.visible)
                    out.push(c);
                walk(c);
            }
        };
        walk(item);
        return out;
    }

    function key(m, k, text) {
        const e = {
            key: k,
            text: text,
            accepted: false
        };
        m.press(e);
        return e.accepted;
    }

    Component.onCompleted: {
        const pixel = (reach, named) => dev("p", "Pixel 8", reach, named);
        const work = (reach, named) => dev("w", "Work laptop", reach, named);
        const alpha = reach => dev("a", "Alpha tab", reach, false);

        // P.openOn on the rows (in reach first, as menuRows puts them).
        eq("openOn: first named in reach", P.openOn([alpha(true), work(true, true), pixel(false, true)], ""), 1);
        eq("openOn: named beats the last chosen", P.openOn([alpha(true), work(true, true)], "a"), 1);
        eq("openOn: no named in reach, the last chosen", P.openOn([alpha(true), dev("b", "Beta", true, false), pixel(false, true)], "b"), 1);
        eq("openOn: the last chosen gone, the first", P.openOn([alpha(true), pixel(false, true)], "gone"), 0);
        eq("openOn: nothing, the first", P.openOn([alpha(true), dev("b", "Beta", true, false)], ""), 0);

        // The real menu: the configured device in reach, never the alphabetic first.
        Connect.chosen = "";
        let m = menu.createObject(null, {
            info: info([pixel(false, true), work(true, true), alpha(true)])
        });
        eq("opens on the first configured in reach", m.device?.id, "w");
        eq("its row lit", rows(m).map(r => r.chosen), [true, false, false]);
        m.destroy();

        // Nothing configured ("*"): the first row, until one is chosen.
        const star = () => info([alpha(true), dev("b", "Beta", true, false), dev("c", "Gamma", true, false)]);
        m = menu.createObject(null, {
            info: star()
        });
        eq("nothing configured: the first row", m.device?.id, "a");
        const r = rows(m);
        eq("three rows", r.length, 3);
        r[2].clicked();
        eq("a click selects", m.device?.id, "c");
        eq("and is remembered", Connect.chosen, "c");
        eq("the clicked row lit", rows(m).map(x => x.chosen), [false, false, true]);
        eq("j moves down (wraps)", [key(m, 0, "j"), m.device?.id], [true, "a"]);
        eq("k moves up", [key(m, 0, "k"), m.device?.id], [true, "c"]);
        eq("↑ moves up", [key(m, Qt.Key_Up, ""), m.device?.id], [true, "b"]);
        eq("↓ moves down", [key(m, Qt.Key_Down, ""), m.device?.id], [true, "c"]);
        m.destroy();

        // The next opening: the device chosen before.
        m = menu.createObject(null, {
            info: star()
        });
        eq("reopened on the last chosen", m.device?.id, "c");
        rows(m)[1].clicked();
        eq("chosen again", m.device?.id, "b");
        popout.serial++;
        eq("a new opening of the same menu starts from openOn", m.device?.id, "b");
        m.destroy();

        // A configured device in reach wins over the one chosen before.
        m = menu.createObject(null, {
            info: info([pixel(true, true), alpha(true), dev("b", "Beta", true, false)])
        });
        eq("configured in reach beats the last chosen", m.device?.id, "p");
        m.destroy();

        console.log(fails === 0 ? "CONNECTMENU OK " + n : "CONNECTMENU FAILED " + fails + " of " + n);
        Qt.quit();
    }
}
