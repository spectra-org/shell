import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"
import "../shell/modules/calendar"

// The lock screen's calendar entry beside the weather chip: line+count
// (default), line, two, count, and nothing left today (`empty = "text"`).
// FakeCalendar.calendarNow: 13:40, four events left.
Page {
    Grid {
        columns: 2
        columnSpacing: Look.space.xxl
        rowSpacing: Look.space.xl
        verticalItemAlignment: Grid.AlignVCenter

        Label {
            role: "label"
            text: "L5 · line+count"
        }
        CalendarLockEntry {
            look: "line+count"
        }
        Label {
            role: "label"
            text: "L1b · line"
        }
        CalendarLockEntry {
            look: "line"
        }
        Label {
            role: "label"
            text: "L2b · two"
        }
        CalendarLockEntry {
            look: "two"
        }
        Label {
            role: "label"
            text: "L4b · count"
        }
        CalendarLockEntry {
            look: "count"
        }
        Label {
            role: "label"
            text: "L5 · last one"
        }
        CalendarLockEntry {
            look: "line+count"
            pending: Calendar.todayLeft.slice(-1)
        }
        Label {
            role: "label"
            text: "E-a · nothing left"
        }
        CalendarLockEntry {
            pending: []
        }
    }
}
