import QtQuick
import "../shell/core"
import "../shell/designs/minimal"

// Separation inside one dock ([dock] separate): "spaced" (default,
// a frame and even gaps on the dock's surface), "hairline" and
// "cards" (spaced with a lighter card per section). Calendar M (month),
// weather and media in one right-edge panel; the bar on the left.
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

    Row {
        spacing: Look.space.xl

        Repeater {
            model: ["spaced", "hairline", "cards"]

            DockScreen {
                required property string modelData
                label: "separate = \"" + modelData + "\""
                screenW: 760
                screenH: 1200
                player: spotify
                separate: modelData
                calendarView: "month"
                sections: column
            }
        }
    }
}
