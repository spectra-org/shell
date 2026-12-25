import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/modules/bar"

// Bar workspaces: the four looks with fake workspaces (active 2;
// windows on 1, 2, 4, 6), each at rest and mid-slide to 3 (the pill held
// spanning 2 and 3, as the WsLayout mockup). Below, special workspaces
// as in the SpecialWorkspaces2 mockup: magic, music (two windows) and
// chat, each board with none open and with music open; the default
// when = "open" leaves the closed boards empty, the last row is "always".
Page {
    id: page

    function slot(n, symbols) {
        return {
            id: n,
            label: String(n),
            active: n === 2,
            occupied: symbols.length > 0,
            symbols: symbols
        };
    }
    readonly property var slots: [slot(1, ["terminal"]), slot(2, ["language", "forum"]), slot(3, []), slot(4, ["music_note"]), slot(5, []), slot(6, ["sports_esports"])]
    readonly property var looks: ["numbers", "dots", "numbers-merged", "dots-merged"]

    // Spectra's own windows, through the real AppSymbols: 1 a terminal
    // (no desktop entry here), 2 the music app (own app id) and the home
    // overview (class spectra + title), 3 a calendar window and another
    // spectra window, 4 the music and settings windows of the shell.
    function own(id, title) {
        return AppSymbols.symbolForWindow(id, title);
    }
    readonly property var ownSlots: [slot(1, [own("kitty", "")]), slot(2, [own("spectra-music", "Spectra Music"), own("spectra", "Spectra Home")]), slot(3, [own("spectra", "Spectra Calendar"), own("spectra", "Something else")]), slot(4, [own("spectra", "Spectra Music"), own("spectra", "Spectra Settings")])]

    // The mockup's four workspaces: windows on 1, 2 (active) and 4.
    readonly property var shortSlots: [slot(1, []), slot(2, ["language"]), slot(3, []),
        {
            id: 4,
            label: "4",
            active: false,
            occupied: true,
            symbols: []
        }
    ]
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

                                BarWorkspaces {
                                    y: Look.barPadding
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    monitorName: "DP-1"
                                    cfg: ({
                                            shown: 6,
                                            per_monitor: 10,
                                            look: c.modelData
                                        })
                                    slotsOverride: page.slots
                                    specialOverride: ""
                                    specialsOverride: []
                                    spanOverride: bar.modelData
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

                BarWorkspaces {
                    y: Look.barPadding
                    anchors.horizontalCenter: parent.horizontalCenter
                    monitorName: "DP-1"
                    cfg: ({
                            shown: 4,
                            per_monitor: 10,
                            look: "numbers"
                        })
                    slotsOverride: page.ownSlots
                    specialOverride: ""
                    specialsOverride: []
                }
            }
        }

        Grid {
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

                                BarWorkspaces {
                                    y: Look.barPadding
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    monitorName: "DP-1"
                                    cfg: ({
                                            shown: 4,
                                            per_monitor: 10,
                                            look: "dots",
                                            special: Object.assign({
                                                icons: page.icons
                                            }, b.modelData.special)
                                        })
                                    slotsOverride: page.shortSlots
                                    specialOverride: sbar.modelData
                                    specialsOverride: b.modelData.specials ?? page.specials
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
