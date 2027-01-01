import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "fakeLevels.js" as Fake

// The laptop's OSD (166): BO1, the brightness ring named when more than
// one screen has a brightness ("Built-in" for the panel, a monitor by its
// model), alone on the laptop the plain ring; KB, the keyboard backlight's
// levels as ring segments, off to 3 of 3, and a 100-step one as a plain
// ring. In the drawer, out of the right edge.
Page {
    id: page

    // The laptop's panel, and a monitor beside it (both named), or alone.
    readonly property var panel: Fake.screen("eDP-1", 60, "Built-in")
    readonly property var both: [panel, Fake.screen("DP-1", 80, "U2723QE")]

    function keys(label, level, max) {
        return {
            label: label,
            rows: ["keyboard"],
            levels: Fake.state(null, [Fake.keyboard(level, max)])
        };
    }

    readonly property var states: [
        {
            label: "BO1 Built-in",
            rows: ["brightness"],
            monitor: "eDP-1",
            levels: Fake.state(null, both)
        },
        {
            label: "BO1 the DELL",
            rows: ["brightness"],
            monitor: "DP-1",
            levels: Fake.state(null, both)
        },
        {
            label: "alone on the laptop",
            rows: ["brightness"],
            monitor: "eDP-1",
            levels: Fake.state(null, [panel])
        },
        keys("KB off", 0, 3), keys("KB 1 of 3", 1, 3), keys("KB 2 of 3", 2, 3), keys("KB 3 of 3", 3, 3), keys("KB 100 steps", 40, 100),
        {
            label: "volume, brightness, keyboard",
            rows: ["volume", "brightness", "keyboard"],
            monitor: "eDP-1",
            levels: Fake.state(Fake.audio(0.54, false), both.concat([Fake.keyboard(2, 2)]))
        }
    ]

    Grid {
        columns: 5
        spacing: Look.space.xl

        Repeater {
            model: page.states

            Rectangle {
                id: scr
                required property var modelData
                width: 260
                height: 260
                radius: Look.radiusSmall
                clip: true
                color: Look.barFloating ? Theme.surface : Theme.secondaryContainer

                Label {
                    x: Look.space.md
                    y: scr.height - height - Look.space.md
                    role: "caption"
                    text: scr.modelData.label
                }

                EdgeDrawer {
                    edge: "right"
                    shown: true
                    boxWidth: c.width
                    boxHeight: c.height
                    width: implicitWidth
                    height: implicitHeight
                    x: scr.width - width
                    y: Math.round((scr.height - height) / 2)

                    OsdPanelContent {
                        id: c
                        look: "drawer"
                        vertical: true
                        rows: scr.modelData.rows
                        levels: scr.modelData.levels
                        monitor: scr.modelData.monitor ?? ""
                    }
                }
            }
        }
    }
}
