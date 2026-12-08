import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"

// The laptop's OSD (166): BO1, the brightness ring named when more than
// one screen has a brightness ("Built-in" for the panel, a monitor by its
// model), alone on the laptop the plain ring; KB, the keyboard backlight's
// levels as ring segments, off to 3 of 3, and a 100-step one as a plain
// ring. In the drawer, out of the right edge.
Page {
    id: page

    readonly property var states: [
        {
            label: "BO1 Built-in",
            rows: ["brightness"],
            target: "eDP-1",
            name: "Built-in",
            b: 60,
            named: true
        },
        {
            label: "BO1 the DELL",
            rows: ["brightness"],
            target: "DP-1",
            name: "U2723QE",
            b: 80,
            named: true
        },
        {
            label: "alone on the laptop",
            rows: ["brightness"],
            target: "eDP-1",
            name: "Built-in",
            b: 60,
            named: false
        },
        {
            label: "KB off",
            rows: ["keyboard"],
            kbd: {
                level: 0,
                max: 3
            }
        },
        {
            label: "KB 1 of 3",
            rows: ["keyboard"],
            kbd: {
                level: 1,
                max: 3
            }
        },
        {
            label: "KB 2 of 3",
            rows: ["keyboard"],
            kbd: {
                level: 2,
                max: 3
            }
        },
        {
            label: "KB 3 of 3",
            rows: ["keyboard"],
            kbd: {
                level: 3,
                max: 3
            }
        },
        {
            label: "KB 100 steps",
            rows: ["keyboard"],
            kbd: {
                level: 40,
                max: 100
            }
        },
        {
            label: "volume, brightness, keyboard",
            rows: ["volume", "brightness", "keyboard"],
            target: "eDP-1",
            name: "Built-in",
            b: 60,
            named: true,
            kbd: {
                level: 2,
                max: 2
            }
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
                        volume: 0.54
                        target: scr.modelData.target ?? ""
                        brightness: scr.modelData.b ?? 0
                        named: scr.modelData.named ?? false
                        screenLabel: scr.modelData.name ?? ""
                        kbd: scr.modelData.kbd ?? ({
                                level: 0,
                                max: 0
                            })
                    }
                }
            }
        }
    }
}
