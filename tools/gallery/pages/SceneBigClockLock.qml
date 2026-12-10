pragma ComponentBehavior: Bound

import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/modules/lock"

// The big clock (163) under the lock that covers it: the big clock's face
// on the whole screen and, over it at half strength, the split lock's
// layout of the same monitor (the real LockSplitLayout, its entries as
// LockView takes them). Aligned, the two read as one crisp clock. The
// outlines are each one's clock and date; the line at the top gives their
// offsets in px, and the render fails on any that is not 0. With the
// field on the monitor (the left group is taller, so the clock higher) and
// without. Pages BigClockLock(NoField) at 2560 × 1440 and
// BigClockLockLaptop(NoField) at 1536 × 960 (the lock one size down, 168).
Item {
    id: scene

    // The field goes on DP-1 and eDP-1 (the pages' screens with the field),
    // not on DP-2 and eDP-2.
    property string screenName: "DP-1"

    readonly property var galleryState: ({
            lock: Object.assign({}, Fake.state("filled", "rubik").lock, {
                input: "main",
                input_monitors: ["DP-1", "eDP-1"]
            })
        })
    width: 2560
    height: 1440

    readonly property bool inputHere: Lock.showsInput(screenName)

    Rectangle {
        anchors.fill: parent
        color: Theme.surfaceContainerLowest
    }

    BigClockFace {
        id: face
        screenName: scene.screenName
        screenW: scene.width
        screenH: scene.height
    }

    LockSplitLayout {
        id: lock
        anchors.fill: parent
        opacity: 0.5
        entries: Lock.entriesFor(scene.screenName, scene.inputHere)
        input: scene.inputHere
        dashOpen: false
    }

    // The LockEntry named `name` under `item`, or null.
    function entry(item: Item, name: string): Item {
        for (const c of item.children) {
            if (c.name === name && c.item !== undefined)
                return c;
            const d = entry(c, name);
            if (d)
                return d;
        }
        return null;
    }

    function rectOf(e: Item): rect {
        return e ? e.mapToItem(scene, 0, 0, e.width, e.height) : Qt.rect(0, 0, 0, 0);
    }

    property var report: []
    function measure(): void {
        const out = [];
        for (const name of ["clock", "date"]) {
            const a = rectOf(entry(face, name));
            const b = rectOf(entry(lock, name));
            out.push({
                name: name,
                a: a,
                b: b,
                dx: Math.round((a.x - b.x) * 100) / 100,
                dy: Math.round((a.y - b.y) * 100) / 100,
                dw: Math.round((a.width - b.width) * 100) / 100,
                dh: Math.round((a.height - b.height) * 100) / 100
            });
        }
        report = out;
        for (const r of out) {
            if (r.dx !== 0 || r.dy !== 0 || r.dw !== 0 || r.dh !== 0)
                console.warn("GALLERY FAIL big clock off the lock's " + r.name + " by " + JSON.stringify(r));
        }
    }
    Timer {
        interval: 600
        running: true
        onTriggered: scene.measure()
    }

    Repeater {
        model: scene.report

        Item {
            id: pair
            required property var modelData
            Rectangle {
                x: pair.modelData.a.x
                y: pair.modelData.a.y
                width: pair.modelData.a.width
                height: pair.modelData.a.height
                color: "transparent"
                border.color: Theme.primary
                border.width: 1
            }
            Rectangle {
                x: pair.modelData.b.x - 3
                y: pair.modelData.b.y - 3
                width: pair.modelData.b.width + 6
                height: pair.modelData.b.height + 6
                color: "transparent"
                border.color: Theme.error
                border.width: 1
            }
        }
    }

    Label {
        x: Look.space.xl
        y: Look.space.xl
        role: "body"
        text: scene.width + " × " + scene.height + (scene.inputHere ? ", field here" : ", no field") + (lock.small ? ", small (168)" : "") + " · big clock − lock: " + scene.report.map(r => r.name + " dx " + r.dx + " dy " + r.dy + " dw " + r.dw + " dh " + r.dh + " (at " + Math.round(r.a.x) + ", " + Math.round(r.a.y) + ")").join(" · ")
    }
}
