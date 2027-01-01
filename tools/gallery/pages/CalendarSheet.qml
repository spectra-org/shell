import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"
import "../shell/modules/calendar"

// The calendars sheet with Work hidden: closed (the header's
// "3/4"), open at M, S and L floating (L: the right-click menu on Family),
// and open in a dock panel.
Page {
    id: page

    function refresh(): void {
        const l = Daemon.state?.look ?? {
            style: "filled",
            font: "rubik"
        };
        Daemon.state = Fake.state(l.style, l.font);
        CalendarLink.info = FakeCalendar.calendarInfo;
        CalendarLink.reply = {
            from: "2026-10-26",
            to: "2026-12-07",
            hidden: false,
            events: FakeCalendar.calendarEvents
        };
    }

    Component.onCompleted: {
        FakeCalendar.calendarHidden = ["work"];
        refresh();
        Calendar.sheetOn = "DP-1";
        menuTimer.start();
    }
    Component.onDestruction: {
        Calendar.sheetOn = "";
        FakeCalendar.calendarHidden = [];
        refresh();
    }

    // The menu opens once the sheet is laid out.
    Timer {
        id: menuTimer
        interval: 300
        onTriggered: large.openMenu([
            {
                key: "only",
                text: "Only Family",
                icon: "filter_center_focus"
            },
            {
                key: "all",
                text: "Show all",
                icon: "done_all"
            },
            {
                key: "web",
                text: "Open in Nextcloud",
                icon: "open_in_new"
            }
        ], familyAnchor, null)
    }

    FakePlayer {
        id: spotify
    }

    Column {
        spacing: Look.space.xl

        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Closed · M, the header says 3/4"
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
                    text: "CT5 · M month, sheet open"
                }
                CalendarWidgetContent {
                    layout: "m"
                    view: "month"
                    sheetOpen: true
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "CT5 · S agenda, sheet open"
                }
                CalendarWidgetContent {
                    layout: "s"
                    view: "agenda"
                    sheetOpen: true
                }
            }
        }
        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "CT5 · L, right-click on Family"
                }
                CalendarWidgetContent {
                    id: large
                    layout: "l"
                    view: "month"
                    sheetOpen: true

                    Item {
                        id: familyAnchor
                        x: 560
                        y: 260
                        width: 384
                        height: 48
                    }
                }
            }
            DockScreen {
                label: "CT5 · docked panel (size m), sheet open"
                screenW: 760
                screenH: 860
                player: spotify
                calendarView: "month"
                sections: [
                    {
                        group: "calendar",
                        look: "panel",
                        top: true,
                        size: "m"
                    }
                ]
            }
        }
    }
}
