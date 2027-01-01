import Quickshell
import QtQuick
import "platform"

// Tests for the view host's design views. Run with run.sh (it copies this
// next to a copy of the shell, with a design `probe` that replaces the
// clock). Prints "VIEWOVERRIDE OK <n>" or "VIEWOVERRIDE FAIL ..." lines.
ShellRoot {
    id: probe

    ViewSlot {
        id: node
        view: "clock"
        slot: "bar"
        cfg: ({
                format: "hh:mm"
            })
    }
    ViewSlot {
        id: own
        view: "clock:chat"
        slot: "bar"
        design: "probe"
        overrides: ({
                probe: ["clock"]
            })
        monitor: "DP-9"
    }
    ViewSlot {
        id: misfit
        view: "clock"
        slot: "popout"
        design: "probe"
        overrides: ({
                probe: ["clock"]
            })
    }

    Timer {
        interval: 1500
        running: true
        onTriggered: {
            let n = 0;
            let fails = 0;
            function eq(name, got, want) {
                n++;
                if (JSON.stringify(got) !== JSON.stringify(want)) {
                    fails++;
                    console.log("VIEWOVERRIDE FAIL " + name + ": got " + JSON.stringify(got) + " want " + JSON.stringify(want));
                }
            }
            eq("the node's view loads", node.url.endsWith("/nodes/clock/ClockBar.qml") && node.item !== null, true);
            eq("the design's view wins", own.url.endsWith("/designs/probe/views/clock.qml"), true);
            eq("it is loaded", own.item?.mark ?? "", "override");
            eq("arg reaches a view that declares it", own.item?.arg ?? "", "chat");
            eq("monitor too", own.item?.monitor ?? "", "DP-9");
            eq("a view that does not fit stays empty", [misfit.url, misfit.empty], ["", true]);
            console.log(fails === 0 ? "VIEWOVERRIDE OK " + n : "VIEWOVERRIDE FAILED " + fails + " of " + n);
            Qt.quit();
        }
    }
}
