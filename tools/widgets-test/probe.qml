import Quickshell
import Quickshell.Wayland
import QtQuick
import "designs/minimal"
import "modules/placement"

// Desktop widgets in a nested Hyprland (live.sh copies the shell next to
// this file): three real DesktopWidget windows on the first screen (the top-left
// corner free), two
// plain cards and one that expands like the calendar (a click grows it,
// takes the keyboard on a click; it collapses when the keyboard goes elsewhere).
// Prints "T <ms> <what>" lines: every placement, every change of a
// widget's spot, slide, window state, expansion and input region. The
// script reads them back (live.sh). Never on a real session.
ShellRoot {
    id: root

    function log(s: string): void {
        console.log("T " + (Date.now() % 1000000) + " " + s);
    }

    component Card: DesktopWidget {
        id: w
        property color tint: "teal"
        available: true
        screen: Quickshell.screens[0]
        card: face
        Rectangle {
            id: face
            width: 300
            height: 200
            radius: 12
            color: w.tint
        }
    }

    Card {
        id: a
        group: "probe-a"
        homeSpot: "top-right"
        tint: "teal"
    }
    Card {
        id: b
        group: "probe-b"
        homeSpot: "bottom-right"
        tint: "orange"
    }

    // Like CalendarWidget: the window keeps the expanded size, the input
    // region is the card.
    DesktopWidget {
        id: cal
        property bool expanded: false
        group: "probe-cal"
        homeSpot: "bottom-left"
        available: true
        screen: Quickshell.screens[0]
        card: small
        boxWidth: 700
        boxHeight: 500
        keyboard: true
        maskItem: box
        onFocusLost: if (expanded)
            expanded = false
        Timer {
            interval: 800
            running: cal.expanded && !cal.pointerInside
            onTriggered: cal.expanded = false
        }
        // PROBE_BUSY_MS: the GUI thread is busy that long right after the
        // card expands, like the real calendar laying out its L view.
        readonly property int busyMs: parseInt(Quickshell.env("PROBE_BUSY_MS") ?? "0") || 0
        onExpandedChanged: if (expanded && busyMs > 0)
            busy.restart()
        Timer {
            id: busy
            interval: 10
            onTriggered: {
                const end = Date.now() + cal.busyMs;
                while (Date.now() < end) {}
            }
        }
        Item {
            id: small
            visible: false
            width: 300
            height: 200
        }
        Rectangle {
            id: box
            width: cal.expanded ? 700 : 300
            height: cal.expanded ? 500 : 200
            y: cal.boxHeight - height
            radius: 12
            color: "steelblue"
            focus: true
            Keys.onPressed: event => {
                root.log("cal key " + event.text);
                if (event.key === Qt.Key_Escape)
                    cal.expanded = false;
            }
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    root.log("cal clicked");
                    cal.expanded = true;
                }
            }
        }
    }

    property string lastPlaced: ""
    property var lastSeen: ({})
    Timer {
        interval: 20
        running: true
        repeat: true
        onTriggered: {
            const p = JSON.stringify(Placement.placed);
            if (p !== root.lastPlaced) {
                root.lastPlaced = p;
                root.log("PLACED " + p);
            }
            const seen = {};
            for (const [n, w] of [["a", a], ["b", b], ["cal", cal]]) {
                const s = "spot=" + w.spot + " slide=" + w.slide.toFixed(2) + " shown=" + w.visible + " busy=" + w.busy + (w === cal ? " expanded=" + cal.expanded + " grab=" + cal.grabbing + " mask=" + cal.mask.x + "," + cal.mask.y + "," + cal.mask.width + "x" + cal.mask.height + " kb=" + cal.WlrLayershell.keyboardFocus + " has=" + cal.hasKeyboard + " in=" + cal.pointerInside + " af=" + box.activeFocus : "");
                if (root.lastSeen[n] !== s)
                    root.log("W " + n + " " + s);
                seen[n] = s;
            }
            root.lastSeen = seen;
        }
    }
}
