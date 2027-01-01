pragma ComponentBehavior: Bound

import QtQuick
import ".."
import "../../../core"
import "../../../modules/osd"

// One level of the OSD, as a ring or a slider: how it reads, and what the
// wheel, a drag and a click do to it.
//   level:      the level@1 item (with its `node`), null for none
//   name:       shown beside the ring, "" for none
//   labelWidth: room for names beside the rings (0: no entry has one)
Item {
    id: entry

    property var level: null
    property string name: ""
    property int labelWidth: 0
    property string look: "drawer"
    property bool rings: true
    property bool vertical: true
    // Track changes: show the number while the value moves.
    property bool active: false
    // Show the number always (gallery).
    property bool numbers: false

    readonly property bool off: level?.off ?? false
    readonly property int steps: level?.steps ?? 0
    readonly property bool toggles: level?.toggles ?? false
    readonly property string symbol: level?.icon ?? ""
    readonly property color accent: off ? Theme.outline : level?.tone === "secondary" ? Theme.secondary : level?.tone === "tertiary" ? Theme.tertiary : Theme.primary

    // A screen's level writes slowly: wheel ticks step from the last target
    // not yet reported back (-1: none) instead of the stale `current`.
    readonly property real current: level?.value ?? 0
    property real pending: -1
    onCurrentChanged: {
        if (Math.abs(current - pending) < 0.001)
            pending = -1;
    }
    readonly property real value: pending >= 0 ? pending : current

    // The name's second line.
    readonly property string valueText: {
        const percent = Math.round(value * 100) + " %";
        if (steps === 0)
            return percent;
        if (off)
            return "Off";
        return steps > 10 ? percent : Math.round(value * steps) + " of " + steps;
    }

    // While the value changes, a ring's symbol fades to the percentage, and
    // back after `osdNumberMs`. Never for a level in steps.
    property bool showNumber: false
    readonly property bool numberShown: (showNumber || numbers) && steps === 0
    onValueChanged: {
        if (active) {
            showNumber = true;
            numberTimer.restart();
        }
    }
    Timer {
        id: numberTimer
        interval: Look.osdNumberMs
        onTriggered: entry.showNumber = false
    }

    function set(v: real): void {
        pending = -1;
        if (level)
            Osd.set(level, v);
    }
    function step(dir: int): void {
        if (!level)
            return;
        if (!level.monitor)
            return Osd.step(level, dir);
        pending = Math.max(0, Math.min(1, Math.round((value + dir * 0.05) * 100) / 100));
        pendingReset.restart();
        Osd.set(level, pending);
    }
    function toggle(): void {
        if (toggles)
            Osd.toggle(level);
    }

    implicitWidth: view.item?.width ?? 0
    implicitHeight: view.item?.height ?? 0
    width: implicitWidth
    height: implicitHeight

    // The monitor may round or ignore a write: give up on the pending value
    // after a while and follow `current` again.
    Timer {
        id: pendingReset
        interval: 1500
        onTriggered: entry.pending = -1
    }

    Loader {
        id: view
        sourceComponent: entry.rings ? ringView : sliderView
    }

    Component {
        id: ringView

        OsdRing {
            entry: entry
        }
    }
    Component {
        id: sliderView

        OsdSlider {
            entry: entry
        }
    }
}
