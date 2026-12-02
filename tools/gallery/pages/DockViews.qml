import QtQuick
import "../shell/core"
import "../shell/designs/minimal"

// The calendar fills a dock panel in every view: the default
// (agenda, no view set), month split
// (the day list gets the extra height), week (more hours), bars (taller
// rows); size M with media pinned at the bottom.
Page {
    FakePlayer {
        id: spotify
    }

    readonly property var column: [
        {
            group: "calendar",
            look: "panel",
            top: true,
            size: "m"
        },
        {
            group: "media",
            look: "panel",
            top: false,
            size: 360
        }
    ]

    Row {
        spacing: Look.space.xl

        DockScreen {
            label: "default: agenda (size m, 087)"
            screenW: 760
            screenH: 1200
            player: spotify
            sections: column
        }
        DockScreen {
            label: "month split fills (size m)"
            screenW: 760
            screenH: 1200
            player: spotify
            calendarView: "month"
            sections: column
        }
        DockScreen {
            label: "week fills (size m)"
            screenW: 760
            screenH: 1200
            player: spotify
            calendarView: "week"
            sections: column
        }
        DockScreen {
            label: "month split fills (size s, weather)"
            screenW: 560
            screenH: 1200
            player: spotify
            calendarView: "month"
            sections: [
                {
                    group: "calendar",
                    look: "panel",
                    top: true,
                    size: "s"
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
