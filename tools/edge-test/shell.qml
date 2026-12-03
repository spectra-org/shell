import Quickshell
import QtQuick
import "shell/designs/minimal"

// Pieces joined to a screen edge reach it (154): a dock of cards from a top
// and a bottom corner spans the screen on either edge, a card that nearly
// fills it too, a short card keeps its one edge; the launcher at "bar"
// meets the top edge beside the bar. The real WidgetDockBody and
// LauncherFrame in fake 1920 x 1080 screens, the default (flush) style.
// Run with run.sh. Prints "EDGE OK <n>" or "EDGE FAIL ..." lines.
ShellRoot {
    id: root

    property int n: 0
    property int fails: 0

    function eq(name, got, want) {
        n++;
        const g = JSON.stringify(got), w = JSON.stringify(want);
        if (g !== w) {
            fails++;
            console.log("EDGE FAIL " + name + ": got " + g + " want " + w);
        }
    }

    readonly property var demo: [
        {
            group: "calendar",
            look: "card",
            top: true,
            size: "s",
            height: 300
        },
        {
            group: "weather",
            look: "card",
            top: true,
            size: 360
        },
        {
            group: "media",
            look: "card",
            top: false,
            size: 360
        }
    ]

    function card(top) {
        return [
            {
                group: "weather",
                look: "card",
                top: top,
                size: 360
            }
        ];
    }

    FloatingWindow {
        implicitWidth: 1920
        implicitHeight: 1080
        visible: true

        WidgetDockBody {
            id: right
            width: implicitWidth
            height: 1080
            edge: "right"
            sections: root.demo
        }
        WidgetDockBody {
            id: left
            width: implicitWidth
            height: 1080
            edge: "left"
            merged: true
            inset: Look.dockOverlap
            sections: root.demo
        }
        WidgetDockBody {
            id: short
            width: implicitWidth
            height: 1080
            sections: root.card(false)
        }
        // As tall as its card plus a little less than two fillets.
        WidgetDockBody {
            id: full
            width: implicitWidth
            height: short.fit.used > 0 ? short.fit.used + 2 * Look.barFillet - 1 : 0
            sections: root.card(true)
        }
        LauncherFrame {
            id: launcher
            width: 1920
            height: 1080
            position: "bar"
            reserve: Look.barWidth + 2 * Look.barMargin
            shown: true
            results: []
        }
    }

    function check() {
        for (const [name, d] of [["right", right], ["merged left", left]]) {
            eq(name + ": all three fit", d.fitting, ["calendar", "weather", "media"]);
            eq(name + ": cards from both corners make a panel", d.look, "panel");
            eq(name + ": from the top", d.bodyY, 0);
            eq(name + ": to the bottom", d.bodyY + d.bodyH, 1080);
            eq(name + ": media at the bottom", Math.round(d.layoutYs.ys.media + d.heights.media + d.frame), 1080);
            eq(name + ": joins both bar fillets", d.join, "both");
        }
        eq("short card: a card", short.look, "card");
        eq("short card: at the bottom", short.bodyY + short.bodyH, 1080);
        eq("short card: leaves the top free", short.bodyY > 2 * Look.barFillet, true);
        eq("nearly full card: a panel", full.look, "panel");
        eq("nearly full card: top", full.bodyY, 0);
        eq("nearly full card: bottom", full.bodyY + full.bodyH, full.height);
        const box = launcher.box;
        eq("launcher bar: joined to the top", box.y, 0);
        eq("launcher bar: beside the bar", Math.round(box.mapToItem(launcher, 0, 0).x), Look.barWidth + 2 * Look.barMargin);
        console.log("EDGE numbers: dock right y " + right.bodyY + " h " + right.bodyH + " of 1080; card short y " + short.bodyY + " h " + short.bodyH + "; launcher box y " + box.y + " h " + box.height);
        console.log(fails === 0 ? "EDGE OK " + n : "EDGE FAIL " + fails + " of " + n);
        Qt.quit();
    }

    // Wait until the sections reported their heights and the slides ended.
    Timer {
        property int tries: 0
        interval: 100
        repeat: true
        running: true
        onTriggered: {
            tries++;
            const ready = right.fitting.length === 3 && left.fitting.length === 3 && short.fitting.length === 1 && full.fitting.length === 1 && right.progress >= 1 && launcher.progress >= 1;
            if (ready || tries > 100) {
                stop();
                root.check();
            }
        }
    }
}
