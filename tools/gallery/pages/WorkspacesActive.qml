import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"

// Bar workspaces with [bar.workspaces] only = "active" (PW1 of the
// Plugins mockup): the fake monitor has workspaces 1-4, the active one
// changes per board; the module keeps only it, numbered, with its
// windows' symbols and the focused one filled. Boards: four windows
// (the chat focused), nine with max_windows = 5 (the focused one past the
// cap stays in, "+4"), an empty workspace, focus on another monitor,
// focused = false, and only = "all" with max_windows = 2 (all filled, as
// focused applies only to "active").
Page {
    id: page

    function slot(n, active, symbols, focused) {
        return {
            id: n,
            label: String(n),
            active: active,
            occupied: symbols.length > 0,
            symbols: symbols,
            focused: focused
        };
    }
    readonly property var four: ["terminal", "language", "code", "forum"]
    readonly property var nine: ["terminal", "language", "code", "forum", "music_note", "terminal", "mail", "description", "folder"]
    // The monitor's workspaces with `n` active holding `symbols`.
    function slots(n, symbols, focused) {
        const others = {
            1: ["terminal"],
            2: [],
            3: ["sports_esports"],
            4: []
        };
        return [1, 2, 3, 4].map(i => i === n ? slot(i, true, symbols, focused) : slot(i, false, others[i], -1));
    }

    readonly property var boards: [
        {
            title: "PW1: four windows",
            slots: slots(2, four, 3),
            cfg: {}
        },
        {
            title: "nine, max_windows = 5",
            slots: slots(2, nine, 7),
            cfg: {
                max_windows: 5
            }
        },
        {
            title: "empty workspace",
            slots: slots(4, [], -1),
            cfg: {}
        },
        {
            title: "focus elsewhere",
            slots: slots(2, four, -1),
            cfg: {}
        },
        {
            title: "focused = false",
            slots: slots(2, four, 2),
            cfg: {
                focused: false
            }
        },
        {
            title: "only = all, max 2",
            slots: slots(2, four, 2),
            cfg: {
                only: "all",
                max_windows: 2
            }
        }
    ]

    Row {
        spacing: Look.space.xxl

        Repeater {
            model: page.boards

            Column {
                id: b
                required property var modelData
                spacing: Look.space.sm

                Label {
                    role: "caption"
                    text: b.modelData.title
                }

                Surface {
                    width: Look.barWidth
                    height: 300
                    level: Look.barLevel
                    radius: Look.barFloating ? Look.radiusFull : Look.radiusSmall

                    BarWorkspaces {
                        y: Look.barPadding
                        anchors.horizontalCenter: parent.horizontalCenter
                        monitorName: "DP-1"
                        cfg: Object.assign({
                            shown: 4,
                            per_monitor: 10,
                            look: "dots",
                            only: "active"
                        }, b.modelData.cfg)
                        slotsOverride: b.modelData.slots
                        specialOverride: ""
                        specialsOverride: []
                    }
                }
            }
        }
    }
}
