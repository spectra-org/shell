import QtQuick
import "../../../core"
import ".."
import "../blocks"

// The hours and days of the weather widget (`[weather.widget] hours`):
// "curve" (the temperature curve, then three days with range bars),
// "columns" (hour columns, then day rows) or "toggle" (one strip,
// an Hours | Days switch; it keeps the taller one's height, so switching
// never moves the card). Set `width`.
//   mode:   "curve" | "columns" | "toggle"
//   hourly, daily: the forecast (today first)
//   wide:   12 hours (else 8)
Column {
    id: root

    property string mode: "curve"
    property var hourly: []
    property var daily: []
    property bool wide: width >= Look.widgetWideAt
    property bool showDays: false

    readonly property var hours: hourly.slice(0, wide ? 12 : 8)

    spacing: Look.spacing

    WeatherHoursCurve {
        width: parent.width
        visible: root.mode === "curve" && root.hours.length > 0
        hours: root.hours
        daily: root.daily
    }
    WeatherDays {
        width: parent.width
        visible: root.mode === "curve" && days.length > 0
        look: "tiles"
        days: WeatherFormat.nextDays(root.daily, 3)
    }

    WeatherHoursColumns {
        width: parent.width
        visible: root.mode === "columns" && root.hours.length > 0
        hours: root.hours
        daily: root.daily
    }
    WeatherDays {
        width: parent.width
        visible: root.mode === "columns" && days.length > 0
        look: "rows"
        days: WeatherFormat.nextDays(root.daily, 3)
    }

    Item {
        width: parent.width
        visible: root.mode === "toggle"
        height: Look.control.md

        Label {
            anchors.verticalCenter: parent.verticalCenter
            role: "label"
            color: Theme.onSurfaceVariant
            font.capitalization: Font.AllUppercase
            font.letterSpacing: 1
            text: root.showDays ? "Next days" : "Next hours"
        }
        Segmented {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            interactive: true
            options: [
                {
                    text: "Hours"
                },
                {
                    text: "Days"
                }
            ]
            current: root.showDays ? 1 : 0
            onPicked: i => root.showDays = i === 1
        }
    }
    Item {
        width: parent.width
        visible: root.mode === "toggle"
        height: Math.max(toggleHours.implicitHeight, toggleDays.implicitHeight)

        WeatherHoursCurve {
            id: toggleHours
            width: parent.width
            visible: !root.showDays
            hours: root.hours
            daily: root.daily
        }
        WeatherDays {
            id: toggleDays
            width: parent.width
            visible: root.showDays
            look: "columns"
            days: WeatherFormat.nextDays(root.daily, root.wide ? 7 : 5)
        }
        WheelHandler {
            onWheel: e => root.showDays = e.angleDelta.y < 0
        }
    }
}
