import QtQuick
import "../shell/designs/minimal"

// The bar's edge and corners as whole desktops (the docs site, 147): the
// hero desk (SceneDesktop) with a tray; one scene per value, the others at
// their defaults. The corner scenes leave the dock out, so the screen
// corners away from the bar show.
Page {
    id: page

    readonly property var entries: ["workspaces", "spacer", "tray", "weather", "clock", "audio", "modes"]
    readonly property var cases: [
        {
            label: "left",
            dock: true,
            bar: {}
        },
        {
            label: "right",
            dock: true,
            bar: {
                position: "right"
            }
        },
        {
            label: "all",
            dock: false,
            bar: {}
        },
        {
            label: "round",
            dock: false,
            bar: {
                corners: "round"
            }
        },
        {
            label: "square",
            dock: false,
            bar: {
                corners: "square"
            }
        }
    ]

    Grid {
        columns: 2
        spacing: Look.space.xl

        Repeater {
            model: page.cases

            SceneCase {
                id: c
                required property var modelData
                label: modelData.label

                SceneDesktop {
                    dock: c.modelData.dock
                    bar: Object.assign({
                        entries: page.entries
                    }, c.modelData.bar)
                    trayItems: FakeTray.yours
                }
            }
        }
    }
}
