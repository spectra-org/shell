import QtQuick
import "../shell/core"
import "../shell/designs/minimal"

// A dock on the bar's edge: one shape with the bar, the bar's
// fillets at the dock's outer corners (flush), or one gap beside the
// floating bar (outlined). Left bar with a panel (corners "all"), with a
// card at the top, a card at the bottom, and a panel beside a "square" bar.
Page {
    Row {
        spacing: Look.space.xl

        DockScreen {
            label: "bar + DK1 panel"
            screenW: 760
            edge: "left"
            sections: [
                {
                    group: "calendar",
                    look: "panel",
                    top: true,
                    size: "m"
                }
            ]
        }
        DockScreen {
            label: "bar + DK2 card, top"
            screenW: 560
            edge: "left"
            sections: [
                {
                    group: "weather",
                    look: "card",
                    top: true,
                    size: 360
                }
            ]
        }
        DockScreen {
            label: "bar + DK2 card, bottom"
            screenW: 560
            edge: "left"
            sections: [
                {
                    group: "weather",
                    look: "card",
                    top: false,
                    size: 360
                }
            ]
        }
        DockScreen {
            label: "square bar + DK1"
            screenW: 560
            edge: "left"
            corners: "square"
            sections: [
                {
                    group: "weather",
                    look: "panel",
                    top: true,
                    size: 360
                }
            ]
        }
    }
}
