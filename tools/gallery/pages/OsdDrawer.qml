import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "fakeLevels.js" as Fake

// The OSD drawer (default): out of the right edge as a column and out
// of the top edge as a row, in fake screens; normal, muted, and with the
// numbers shown (as while a value changes). The desktop tone is the
// launcher pages', for comparison with its drawers.
Page {
    id: page

    readonly property var states: [
        {
            label: "normal",
            muted: false,
            numbers: false
        },
        {
            label: "muted",
            muted: true,
            numbers: false
        },
        {
            label: "number",
            muted: false,
            numbers: true
        }
    ]

    component Screen: Rectangle {
        id: scr
        property string edge: "right"
        property var st: ({})
        width: 300
        height: 340
        radius: Look.radiusSmall
        clip: true
        // A desktop tone none of the bar levels use, so the joints show (as
        // LauncherScreen).
        color: Look.barFloating ? Theme.surface : Theme.secondaryContainer

        Label {
            x: Look.space.md
            y: scr.height - height - Look.space.md
            role: "caption"
            text: scr.edge + " · " + (scr.st.label ?? "")
        }

        EdgeDrawer {
            id: d
            edge: scr.edge
            shown: true
            boxWidth: c.width
            boxHeight: c.height
            width: implicitWidth
            height: implicitHeight
            x: scr.edge === "right" ? scr.width - width : Math.round((scr.width - width) / 2)
            y: scr.edge === "right" ? Math.round((scr.height - height) / 2) : 0

            OsdPanelContent {
                id: c
                look: "drawer"
                vertical: scr.edge === "right"
                rows: ["volume", "mic", "brightness"]
                levels: Fake.state(Fake.audio(0.54, scr.st.muted ?? false, 0.8, scr.st.muted ?? false), [Fake.screen("DP-1", 70)])
                monitor: "DP-1"
                numbers: scr.st.numbers ?? false
            }
        }
    }

    Column {
        spacing: Look.space.xl

        Repeater {
            model: ["right", "top"]

            Row {
                id: r
                required property string modelData
                spacing: Look.space.xl

                Repeater {
                    model: page.states

                    Screen {
                        required property var modelData
                        edge: r.modelData
                        st: modelData
                    }
                }
            }
        }
    }
}
