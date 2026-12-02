import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"

// An M card expanding into the L layout out of its top-left
// corner: collapsed, a frame half way (the card's size grows, the L content
// is pinned to the corner and clipped), expanded (CalendarLook.expanded,
// the most it takes; on a monitor also at most calendarExpandedShare of
// the usable area).
Page {
    Column {
        spacing: Look.space.xl

        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Collapsed (M)"
                }
                CalendarWidgetContent {
                    layout: "m"
                    view: "month"
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Half way (L content, growing)"
                }
                CalendarWidgetContent {
                    layout: "l"
                    expanded: true
                    wantWidth: CalendarLook.expanded.w
                    wantHeight: CalendarLook.expanded.h
                    width: (CalendarLook.width.m + CalendarLook.expanded.w) / 2
                    height: (CalendarLook.height.m + CalendarLook.expanded.h) / 2
                }
            }
        }
        Column {
            spacing: Look.space.sm
            Label {
                role: "label"
                text: "Expanded · month + day list"
            }
            CalendarWidgetContent {
                layout: "l"
                expanded: true
                wantWidth: CalendarLook.expanded.w
                wantHeight: CalendarLook.expanded.h
            }
        }
    }
}
