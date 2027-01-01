import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../nodes/workspaces" as WsNode
import "fakeWorkspaces.js" as FakeWs

// Special workspaces as in the SpecialWorkspaces2 mockup: magic, music (two
// windows) and chat, each board with none open and with music open; the
// default when = "open" leaves the closed boards empty, the last row is
// "always".
Grid {
    id: page

    // The mockup's four workspaces: windows on 2 (active) and 4 (the
    // mockup's 4 had no symbol; a real workspace with a window has one).
    function shortSlots(specials, open) {
        return FakeWs.state({
            2: ["language"],
            4: ["terminal"]
        }, 2, {}, specials, open);
    }
    readonly property var specials: [
        {
            name: "chat",
            symbols: ["forum"]
        },
        {
            name: "magic",
            symbols: ["terminal"]
        },
        {
            name: "music",
            symbols: ["graphic_eq", "headphones"]
        }
    ]
    readonly property var icons: ({
            magic: "auto_awesome"
        })
    // {title, special: cfg.special (icons added), specials (default page.specials)}
    // when = "open" (the default): closed boards show no specials at all.
    readonly property var boards: [
        {
            title: "pill",
            special: {
                place: "pill"
            }
        },
        {
            title: "inline",
            special: {
                place: "inline"
            }
        },
        {
            title: "swap",
            special: {
                place: "swap"
            }
        },
        {
            title: "show open",
            special: {
                place: "pill",
                show: "open"
            }
        },
        {
            title: "name",
            special: {
                place: "pill",
                name: true
            }
        },
        {
            title: "windows",
            special: {
                place: "pill",
                windows: true
            }
        },
        {
            title: "inline+name+windows, a letter",
            special: {
                place: "inline",
                name: true,
                windows: true
            },
            specials: page.specials.concat([
                {
                    name: "work",
                    symbols: []
                }
            ])
        }
    ]
    readonly property var alwaysBoards: [
        {
            title: "pill, when always",
            special: {
                place: "pill",
                when: "always"
            }
        },
        {
            title: "inline, when always",
            special: {
                place: "inline",
                when: "always"
            }
        },
        {
            title: "swap, when always",
            special: {
                place: "swap",
                when: "always"
            }
        }
    ]

    columns: page.boards.length
    spacing: Look.space.xxl

    Repeater {
        model: page.boards.concat(page.alwaysBoards)

        Column {
            id: b
            required property var modelData
            spacing: Look.space.sm

            Label {
                role: "caption"
                text: b.modelData.title
            }

            Row {
                spacing: Look.space.lg

                Repeater {
                    model: ["", "music"]

                    Surface {
                        id: sbar
                        required property string modelData
                        width: Look.barWidth
                        height: 440
                        level: Look.barLevel
                        radius: Look.barFloating ? Look.radiusFull : Look.radiusSmall

                        Case {
                            states: ({
                                    "workspaces@1": page.shortSlots(b.modelData.specials ?? page.specials, sbar.modelData)
                                })
                            WsNode.WorkspacesBar {
                                y: Look.barPadding
                                anchors.horizontalCenter: parent.horizontalCenter
                                monitor: "DP-1"
                                cfg: ({
                                        shown: 4,
                                        per_monitor: 10,
                                        look: "dots",
                                        special: Object.assign({
                                            icons: page.icons
                                        }, b.modelData.special)
                                    })
                            }
                        }
                    }
                }
            }
        }
    }
}
