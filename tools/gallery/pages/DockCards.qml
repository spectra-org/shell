import QtQuick
import "../shell/core"
import "../shell/designs/minimal"

// Docks of cards that must reach both screen edges (154): cards from a top
// and a bottom corner (the demo's column: calendar and weather top-right,
// media bottom-right) on the right edge and merged with a left bar, and a
// single card nearly as tall as the screen. A short card keeps its one edge.
Page {
    FakePlayer {
        id: spotify
    }

    readonly property var demo: [
        {
            group: "calendar",
            look: "card",
            top: true,
            size: "s",
            height: 300
        },
        {
            group: "weather",
            look: "card",
            top: true,
            size: 360
        },
        {
            group: "media",
            look: "card",
            top: false,
            size: 360
        }
    ]

    Row {
        spacing: Look.space.xl

        DockScreen {
            label: "cards top and bottom, right"
            screenW: 760
            screenH: 1080
            player: spotify
            sections: demo
        }
        DockScreen {
            label: "cards top and bottom, merged left"
            screenW: 760
            screenH: 1080
            edge: "left"
            player: spotify
            sections: demo
        }
        DockScreen {
            label: "one card, nearly full"
            screenW: 520
            screenH: 260
            player: spotify
            sections: [
                {
                    group: "media",
                    look: "card",
                    top: true,
                    size: 360
                }
            ]
        }
        DockScreen {
            label: "one card, short (keeps one edge)"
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
