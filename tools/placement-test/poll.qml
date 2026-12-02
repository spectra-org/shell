import Quickshell
import QtQuick
import "placement"

// For poll.sh: one weather widget on monitor A, top-right, following
// "covered". Placement logs each placement (SPECTRA_PLACEMENT_DEBUG=1).
ShellRoot {
    Component.onCompleted: Placement.set("weather:A", {
        group: "weather",
        home: "A",
        spot: "top-right",
        w: 300,
        h: 200,
        margin: 16,
        follow: "covered",
        candidates: []
    })
}
