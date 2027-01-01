import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"
import "../shell/modules/calendar"
import "../shell/modules/calendar/calendar.js" as C

// The calendar window at 1440 x 900 (a smaller float than
// the 1760 x 1040 default, so it fits the gallery), in one state. The
// CalendarWindow* pages set it: the view, a selected event, the editor,
// a search, a privacy. Fake calendar (Fake), now Friday 20 November 13:40.
//   view:    day | week | month | agenda
//   select:  the title of the event to select ("" = none)
//   edit:    "" | "event" (edit `select`) | "new"
//   query:   a search ("" = none): the fake results match it
//   privacy: none | busy | hidden
//   sidebar, label (none: no caption); winW, winH: the window size
Page {
    id: page

    property string view: "week"
    property string select: ""
    property string edit: ""
    property string query: ""
    property string privacy: "none"
    property bool sidebar: true
    property string label: ""
    property int winW: 1440
    property int winH: 900
    property bool max: false
    property bool own: false
    readonly property var galleryWindow: own ? ({
            ownControls: true,
            frameless: true,
            maximized: page.max
        }) : null

    readonly property var ev: select === "" ? null : Calendar.events.find(e => e.title === select) ?? null

    Component.onCompleted: {
        if (privacy !== "none")
            CalendarLink.info = Object.assign({}, FakeCalendar.calendarInfo, {
                private: privacy
            });
        CalendarDesk.view = view;
        CalendarDesk.sidebar = sidebar;
        CalendarDesk.anchor = "";
        if (query !== "") {
            CalendarDesk.query = query;
            const q = query.toLowerCase();
            CalendarDesk.found = {
                text: query,
                hidden: false,
                more: false,
                events: Calendar.events.filter(e => (e.title + " " + e.location + " " + e.notes).toLowerCase().includes(q))
            };
        }
        if (edit === "new")
            Calendar.openEditor(CalendarDesk.screen, C.newDraft("2026-11-21", 13 * 60, 14 * 60, Calendar.target), null);
        else if (edit === "event" && ev)
            Calendar.openEditor(CalendarDesk.screen, C.draftOf(ev), ev);
        else if (ev)
            Calendar.openPopover(ev, CalendarDesk.screen);
    }
    Component.onDestruction: {
        Calendar.closeAll();
        CalendarDesk.query = "";
        CalendarDesk.found = null;
        if (privacy !== "none")
            CalendarLink.info = FakeCalendar.calendarInfo;
    }

    Column {
        spacing: Look.space.sm

        Label {
            visible: page.label !== ""
            role: "label"
            text: page.label
        }
        Rectangle {
            Component.onCompleted: if (page.label !== "")
                Cells.add(page.label, this)
            width: page.winW
            height: page.winH
            color: Look.surfaceColor("normal")

            CalendarWindowContent {
                anchors.fill: parent
            }
        }
    }
}
