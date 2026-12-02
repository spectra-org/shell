import QtQuick
import "../shell/core"
import "../shell/designs/minimal"

// Docked widgets on the right edge, the bar on the left: a panel
// (default: full height, fillets at top and bottom) with the calendar and
// the weather, and a card (as tall as its content, joined to the screen
// top) with the calendar.
Page {
    Row {
        spacing: Look.space.xl

        DockScreen {
            label: "DK1 panel · calendar + weather, top-right"
            screenW: 860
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
                }
            ]
        }
        DockScreen {
            label: "DK2 card · calendar, top-right"
            screenW: 860
            sections: [
                {
                    group: "calendar",
                    look: "card",
                    top: true,
                    size: "m"
                }
            ]
        }
    }
}
