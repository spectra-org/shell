import QtQuick
import "../shell/core"
import "../shell/designs/minimal"

// The docked agenda at the default size (M, the dock 540 wide) above the
// weather tiles and media, as a panel: the list is longer than the section,
// so its end fades (WA2); in the plain panel and with `separate = "cards"`.
Page {
    FakePlayer {
        id: spotify
    }

    Row {
        spacing: Look.space.xl

        Repeater {
            model: ["spaced", "cards"]

            DockScreen {
                required property string modelData
                label: "agenda, M, " + modelData
                screenW: 640
                screenH: 1100
                separate: modelData
                player: spotify
                calendarView: "agenda"
                sections: [
                    {
                        group: "calendar",
                        look: "panel",
                        top: true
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
        }
    }
}
