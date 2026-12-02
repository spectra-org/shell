import QtQuick
import "../shell/core"
import "../shell/designs/minimal"

// Docked widgets: a full column (calendar and weather at the top,
// media at the bottom: a panel keeps bottom-corner sections at the
// bottom), the same on a short screen where media doesn't fit and floats,
// and a card joined to the screen bottom (media, bottom-right).
Page {
    FakePlayer {
        id: spotify
    }

    Row {
        spacing: Look.space.xl

        DockScreen {
            label: "DK1 full column"
            screenW: 760
            screenH: 1080
            player: spotify
            sections: [
                {
                    group: "calendar",
                    look: "panel",
                    top: true,
                    size: "m"
                },
                {
                    group: "weather",
                    look: "panel",
                    top: true,
                    size: 360
                },
                {
                    group: "media",
                    look: "panel",
                    top: false,
                    size: 360
                }
            ]
        }
        DockScreen {
            label: "overflow"
            screenW: 700
            screenH: 760
            player: spotify
            sections: [
                {
                    group: "calendar",
                    look: "panel",
                    top: true,
                    size: "m"
                },
                {
                    group: "weather",
                    look: "panel",
                    top: true,
                    size: 360
                },
                {
                    group: "media",
                    look: "panel",
                    top: false,
                    size: 360
                }
            ]
        }
        DockScreen {
            label: "DK2 card, bottom-right"
            screenW: 520
            screenH: 720
            player: spotify
            sections: [
                {
                    group: "media",
                    look: "card",
                    top: false,
                    size: 360
                }
            ]
        }
    }
}
