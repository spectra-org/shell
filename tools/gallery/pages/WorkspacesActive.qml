import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../nodes/workspaces" as WsNode
import "fakeWorkspaces.js" as FakeWs

// Bar workspaces with [bar.workspaces] only = "active" (PW1 of the
// Plugins mockup): the fake monitor has workspaces 1-4, the active one
// changes per board; the view keeps only it, numbered, with its
// windows' symbols and the focused one filled. Boards: four windows
// (the chat focused), nine with max_windows = 5 (the focused one past the
// cap stays in, "+4"), an empty workspace, focus on another monitor,
// focused = false, and only = "all" with max_windows = 2 (all filled, as
// focused applies only to "active").
Page {
    id: page

    readonly property var four: ["terminal", "language", "code", "forum"]
    readonly property var nine: ["terminal", "language", "code", "forum", "music_note", "terminal", "mail", "description", "folder"]
    // workspaces@1 with 1-4 on DP-1, `n` active holding `symbols`.
    function slots(n, symbols, focused) {
        const ws = {
            1: ["terminal"],
            2: [],
            3: ["sports_esports"],
            4: []
        };
        ws[n] = symbols;
        return FakeWs.state(ws, n, {
            [n]: focused
        });
    }

    readonly property var boards: [
        {
            title: "PW1: four windows",
            state: slots(2, four, 3),
            cfg: {}
        },
        {
            title: "nine, max_windows = 5",
            state: slots(2, nine, 7),
            cfg: {
                max_windows: 5
            }
        },
        {
            title: "empty workspace",
            state: slots(4, [], -1),
            cfg: {}
        },
        {
            title: "focus elsewhere",
            state: slots(2, four, -1),
            cfg: {}
        },
        {
            title: "focused = false",
            state: slots(2, four, 2),
            cfg: {
                focused: false
            }
        },
        {
            title: "only = all, max 2",
            state: slots(2, four, 2),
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

                    Case {
                        states: ({
                                "workspaces@1": b.modelData.state
                            })
                        WsNode.WorkspacesBar {
                            y: Look.barPadding
                            anchors.horizontalCenter: parent.horizontalCenter
                            monitor: "DP-1"
                            cfg: Object.assign({
                                shown: 4,
                                per_monitor: 10,
                                look: "dots",
                                only: "active"
                            }, b.modelData.cfg)
                        }
                    }
                }
            }
        }
    }
}
