import QtQuick
import "../shell/core"
import "../shell/designs/minimal"

// Docks retract (167, DH1): weather and media docked on the right of the
// main monitor (DP-1), the bar on the left. Left: retracted (nothing at the
// edge, the window takes the width); right: opened with spectra:dock.
// "reserve" (default): the column is taken back, the window makes room;
// "overlay": the dock slides over the window.
//   (states) reserve, overlay
Page {
    id: page

    function state(open: string): var {
        return {
            roles: {
                main: "DP-1"
            },
            dock: {
                separate: "spaced",
                retract: "main",
                stay_open: true,
                open: open
            }
        };
    }
    readonly property var galleryStates: ({
            "reserve": state("reserve"),
            "overlay": state("overlay")
        })

    FakePlayer {
        id: spotify
    }

    readonly property var column: [
        {
            group: "weather",
            look: "panel",
            top: true,
            size: 360
        },
        {
            group: "media",
            look: "panel",
            top: false,
            size: 360
        }
    ]

    Row {
        spacing: Look.space.xl

        Repeater {
            model: [false, true]

            DockScreen {
                required property bool modelData
                label: modelData ? "open = \"" + Cells.variant + "\" (opened)" : "retract = \"main\" (retracted)"
                screenW: 900
                screenH: 760
                player: spotify
                sections: page.column
                opened: modelData
                Component.onCompleted: Cells.add(label, this)
            }
        }
    }
}
