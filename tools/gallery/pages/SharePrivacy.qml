import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/sharing"

// What a share hides (PV1, PB1), as in docs/designs/mockups/SharePrivacy:
// the share card as config says, with music shown for this share, during
// the hold, from the key (pinned, keys), in a relaxed window share; the
// chip with and without the yellow dot.
Page {
    id: page

    // Per item: h hidden (config), s shown for this share, o hidden for
    // this share, l locked, w left to a window share, W hidden by it.
    readonly property var defs: [["notifications", "Notifications", "notifications", "Popups and do not disturb"], ["music", "Music", "music_note", "What plays, bar and widgets"], ["calendar", "Calendar", "calendar_month", "Busy blocks, no event names"], ["wallpaper", "Wallpaper", "wallpaper", "Private folders, share wallpaper"], ["lock", "Lock screen", "lock", "Cards on the lock screen"], ["passwords", "Passwords", "key", "Vault sheets and autofill"]]
    function privacy(st: string, held: bool): var {
        const items = page.defs.map((d, i) => {
            const s = st[i];
            return {
                name: d[0],
                label: d[1],
                icon: d[2],
                hides: d[3],
                hidden: s !== "s" && s !== "w",
                config: true,
                source: s === "s" || s === "o" ? "override" : s === "w" || s === "W" ? "window" : "config",
                by: s === "s" || s === "o" ? "card" : null,
                at: s === "s" || s === "o" ? "14:02:11" : null,
                live: s !== "l" && i < 4
            };
        });
        return {
            active: !held,
            held: held,
            changed: st.indexOf("s") >= 0 || st.indexOf("o") >= 0,
            shown: !held && items.some(i => !i.hidden),
            items: items
        };
    }
    readonly property var screen: ({
            monitors: ["DP-1"],
            window: false,
            full: ["DP-1"],
            regions: [],
            workspaces: [],
            windows: []
        })
    readonly property var cases: [
        {
            label: "a · as config",
            share: page.screen,
            privacy: page.privacy("hhhhll", false)
        },
        {
            label: "b · music shown for this share",
            share: page.screen,
            privacy: page.privacy("hshhll", false)
        },
        {
            label: "c · the hold",
            share: page.screen,
            privacy: page.privacy("hhhhll", true)
        },
        {
            label: "d · from the key (pinned)",
            share: page.screen,
            privacy: page.privacy("hhohll", false),
            pinned: true
        },
        {
            label: "e · relaxed window share",
            share: {
                monitors: [],
                window: true,
                full: [],
                regions: [],
                workspaces: [],
                windows: ["0x1"]
            },
            privacy: page.privacy("wwwwwW", false)
        }
    ]

    Column {
        spacing: Look.space.xl

        Row {
            spacing: Look.space.xl

            Repeater {
                model: page.cases

                Column {
                    id: c
                    required property var modelData
                    spacing: Look.space.sm

                    Text {
                        text: c.modelData.label
                        color: Theme.onSurfaceVariant
                        font.pixelSize: 12
                    }
                    Surface {
                        width: card.width + 2 * Look.padding
                        height: card.implicitHeight + 2 * Look.padding
                        level: Look.barLevel

                        SharingCard {
                            id: card
                            x: Look.padding
                            y: Look.padding
                            share: c.modelData.share
                            privacy: c.modelData.privacy
                            pinned: c.modelData.pinned ?? false
                            keys: c.modelData.pinned ?? false
                            send: (op, items, source) => {}
                        }
                    }
                }
            }
        }

        Row {
            spacing: Look.space.xl

            Repeater {
                model: [false, true]

                Column {
                    id: chip
                    required property bool modelData
                    spacing: Look.space.sm

                    Text {
                        text: chip.modelData ? "PB1: something shown" : "as config"
                        color: Theme.onSurfaceVariant
                        font.pixelSize: 12
                    }
                    Surface {
                        width: Look.barWidth
                        height: Look.barWidth
                        level: Look.barLevel

                        SharingChip {
                            anchors.centerIn: parent
                            pulse: false
                            shown: chip.modelData
                        }
                    }
                }
            }
        }
    }
}
