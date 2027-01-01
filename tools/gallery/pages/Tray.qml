import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../nodes/tray"

// The tray with fake items (tray@1's `groups` scenario): two groups and a
// collapsed rest, both looks, closed and opened. A passive item must not show.
Page {
    id: page

    readonly property var groupsCfg: [
        {
            name: null,
            items: ["discord", "teams"],
            collapsed: false
        },
        {
            name: null,
            items: ["nextcloud", "kdeconnect"],
            collapsed: false
        }
    ]
    readonly property var cases: [
        {
            label: "pills closed",
            look: "pills",
            open: false
        },
        {
            label: "pills opened",
            look: "pills",
            open: true
        },
        {
            label: "divider closed",
            look: "divider",
            open: false
        },
        {
            label: "divider opened",
            look: "divider",
            open: true
        }
    ]

    Row {
        spacing: Look.space.xl

        Repeater {
            model: page.cases

            Column {
                id: c
                required property var modelData
                spacing: Look.space.sm

                Label {
                    role: "caption"
                    text: c.modelData.label
                }

                Surface {
                    width: Look.barWidth
                    height: 400
                    level: Look.barLevel
                    radius: Look.barFloating ? Look.radiusFull : Look.radiusSmall

                    Case {
                        states: ({
                                "tray@1": "groups"
                            })
                        TrayBar {
                            y: Look.barPadding
                            cfg: ({
                                    groups: page.groupsCfg,
                                    rest_collapsed: true,
                                    look: c.modelData.look,
                                    submenu: "title"
                                })
                            expanded: c.modelData.open ? {
                                "#2": true
                            } : {}
                        }
                    }
                }
            }
        }
    }
}
