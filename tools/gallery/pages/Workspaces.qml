import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/modules/bar"
import "../nodes/workspaces" as WsNode
import "fakeWorkspaces.js" as FakeWs

// Bar workspaces: the four looks with fake workspaces (active 2;
// windows on 1, 2, 4, 6), each at rest and mid-slide to 3 (the pill held
// spanning 2 and 3, as the WsLayout mockup). Below: Spectra's own windows,
// then the special workspaces (WorkspaceSpecials).
Page {
    id: page

    // workspaces@1: DP-1 on 2; windows on 1, 2, 4 and 6.
    readonly property var slots: FakeWs.state({
        1: ["terminal"],
        2: ["language", "forum"],
        4: ["music_note"],
        6: ["sports_esports"]
    }, 2)
    readonly property var looks: ["numbers", "dots", "numbers-merged", "dots-merged"]

    // Spectra's own windows, through the real AppSymbols: 1 a terminal
    // (no desktop entry here), 2 the music app (own app id) and the home
    // overview (class spectra + title), 3 a calendar window and another
    // spectra window, 4 the music and settings windows of the shell.
    function own(id, title) {
        return AppSymbols.symbolForWindow(id, title);
    }
    readonly property var ownSlots: FakeWs.state({
        1: [own("kitty", "")],
        2: [own("spectra-music", "Spectra Music"), own("spectra", "Spectra Home")],
        3: [own("spectra", "Spectra Calendar"), own("spectra", "Something else")],
        4: [own("spectra", "Spectra Music"), own("spectra", "Spectra Settings")]
    }, 2)

    // The mid-slide frame: the active pill (it has `toStart`) spanning the
    // slots `from` to `to`, as no state can say it.
    function hold(view: Item, span: var): void {
        const find = it => "toStart" in it ? it : it.children.reduce((found, c) => found ?? find(c), null);
        const pill = find(view);
        const a = view.layout[span.from];
        const b = view.layout[span.to];
        pill.start = a.top;
        pill.end = b.top + b.height;
    }

    Column {
        spacing: Look.space.xxl

        Row {
            spacing: Look.space.xxl

            Repeater {
                model: page.looks

                Column {
                    id: c
                    required property string modelData
                    spacing: Look.space.sm

                    Label {
                        role: "caption"
                        text: c.modelData + "   ·   to 3"
                    }

                    Row {
                        spacing: Look.space.lg

                        Repeater {
                            model: [null,
                                {
                                    from: 1,
                                    to: 2
                                }
                            ]

                            Surface {
                                id: bar
                                required property var modelData
                                width: Look.barWidth
                                height: 360
                                level: Look.barLevel
                                radius: Look.barFloating ? Look.radiusFull : Look.radiusSmall

                                Case {
                                    states: ({
                                            "workspaces@1": page.slots
                                        })
                                    onItemChanged: if (bar.modelData)
                                        page.hold(item, bar.modelData)
                                    WsNode.WorkspacesBar {
                                        y: Look.barPadding
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        monitor: "DP-1"
                                        cfg: ({
                                                shown: 6,
                                                per_monitor: 10,
                                                look: c.modelData
                                            })
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Column {
            spacing: Look.space.sm

            Label {
                role: "caption"
                text: "own windows (102): terminal · music, home · calendar, spectra · music, settings (shell)"
            }

            Surface {
                width: Look.barWidth
                height: 360
                level: Look.barLevel
                radius: Look.barFloating ? Look.radiusFull : Look.radiusSmall

                Case {
                    states: ({
                            "workspaces@1": page.ownSlots
                        })
                    WsNode.WorkspacesBar {
                        y: Look.barPadding
                        anchors.horizontalCenter: parent.horizontalCenter
                        monitor: "DP-1"
                        cfg: ({
                                shown: 4,
                                per_monitor: 10,
                                look: "numbers"
                            })
                    }
                }
            }
        }

        WorkspaceSpecials {}
    }
}
