import Quickshell
import QtQuick
import "shell/core"
import "shell/designs/minimal"
import "shell/modules/launcher"

// The launcher opens at the top, first row selected, no slide from where it
// was left: scroll a long list down, close, open again (with the same rows,
// fewer rows, one row, a prefilled query) and check contentY, the selection
// and the highlight (it must already sit on the row, not be sliding to it).
// No daemon. Prints "REOPEN OK <n>" or "REOPEN FAIL".
ShellRoot {
    id: root

    property int n: 0
    property int fails: 0
    property var results: root.rows(30)

    function rows(count) {
        return Array.from({
            length: count
        }, (_, i) => ({
                    id: "app" + i + ".desktop",
                    name: "App " + i
                }));
    }

    function eq(name, got, want) {
        n++;
        if (JSON.stringify(got) !== JSON.stringify(want)) {
            fails++;
            console.log("REOPEN FAIL " + name + ": got " + JSON.stringify(got) + " want " + JSON.stringify(want));
        }
    }

    function find(item) {
        if (item.rowHeight !== undefined && item.contentY !== undefined)
            return item;
        for (const c of item.children) {
            const f = find(c);
            if (f)
                return f;
        }
        return null;
    }

    function field(item) {
        if (item.placeholder !== undefined && item.keyPressed !== undefined)
            return item;
        for (const c of item.children) {
            const f = field(c);
            if (f)
                return f;
        }
        return null;
    }

    Component {
        id: fakeKey

        QtObject {
            property int key
            property int modifiers
            property bool isAutoRepeat: false
            property bool accepted: false
        }
    }

    function down(times) {
        for (let i = 0; i < times; i++) {
            const e = fakeKey.createObject(root, {
                key: Qt.Key_Down
            });
            field(launcher).keyPressed(e);
            e.destroy();
        }
    }

    FloatingWindow {
        implicitWidth: 1400
        implicitHeight: 800
        visible: true

        LauncherPanelContent {
            id: launcher
            width: 1200
            results: root.results
            shown: Launcher.open
        }
    }

    property var list: null
    property string label: ""
    property var plan: []

    // One scenario: scroll down, close, open with `count` rows (and a query).
    function scenario(name, count, query) {
        return [() => {
                label = name;
                results = rows(30);
                Launcher.open = true;
            }, () => {
                list = find(launcher);
                down(25);
            }, () => {
                eq(name + ": scrolled", list.contentY - list.originY > 0, true);
                Launcher.open = false;
            }, () => {
                results = rows(count);
                Launcher.open = true;
                if (query !== "")
                    Launcher.query = query;
                // Read at once: it must be right before the first frame.
                check("at once");
            }, () => check("after the tick"), () => check("mid-animation")];
    }

    function check(when) {
        const l = find(launcher);
        const w = label + " " + when;
        eq(w + ": at the top", l.contentY - l.originY, 0);
        eq(w + ": currentIndex", l.currentIndex, 0);
        eq(w + ": selected", launcher.current, 0);
        eq(w + ": highlight on the row", l.highlightItem ? l.highlightItem.y : 0, l.currentItem ? l.currentItem.y : 0);
    }

    function run() {
        if (plan.length === 0) {
            console.log(fails === 0 ? "REOPEN OK " + n : "REOPEN FAIL " + fails + " of " + n);
            Qt.exit(fails === 0 ? 0 : 1);
            return;
        }
        const f = plan.shift();
        f();
        stepper.restart();
    }

    Timer {
        id: stepper
        interval: 40
        onTriggered: root.run()
    }

    Component.onCompleted: {
        plan = [].concat(scenario("apps", 30, ""), scenario("filtered", 12, "a"), scenario("calc", 1, "1+1"), scenario("plugins", 9, ">con"));
        stepper.start();
    }
}
