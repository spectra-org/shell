import QtQuick
import "../shell/core"
import "../shell/designs/minimal"

// Agenda fills the dock: a panel with the calendar in the agenda
// view takes the height the weather and media sections leave; with
// `height` set it keeps that height; a week fills too.
Page {
    FakePlayer {
        id: spotify
    }

    Row {
        spacing: Look.space.xl

        DockScreen {
            label: "agenda fills (size s)"
            screenW: 560
            screenH: 1200
            player: spotify
            calendarView: "agenda"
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
        DockScreen {
            label: "agenda, height = 400"
            screenW: 560
            screenH: 1200
            player: spotify
            calendarView: "agenda"
            sections: [
                {
                    group: "calendar",
                    look: "panel",
                    top: true,
                    size: "s",
                    height: 400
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
            label: "week fills (size m)"
            screenW: 760
            screenH: 1200
            player: spotify
            calendarView: "week"
            sections: [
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
        }
    }
}
