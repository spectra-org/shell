import QtQuick
import "../shell/modules/calendar"

// The calendar window over the desktop (SceneCalendar) with one setting
// changed, for the docs site's chips (147): `view` and `sidebar` as the
// window opens, `info` merged over the fake calendar config (time_format,
// week_start). Nothing is selected, so the sidebar shows. The calendar
// reads its config and view from singletons, so each value is a page of
// its own (SceneCalendar<Value>). Gallery only.
//   view, sidebar, info, winW, winH
SceneDesk {
    id: desk

    property string view: "week"
    property bool sidebar: true
    property var info: ({})
    property int winW: 1536
    property int winH: 864

    dock: false

    // CalendarLink drops its state on every failed connect (no service
    // here) and the gallery puts the fake config back: put ours back too.
    function apply(): void {
        const keys = Object.keys(desk.info);
        if (keys.some(k => CalendarLink.info?.[k] !== desk.info[k]))
            CalendarLink.info = Object.assign({}, FakeCalendar.calendarInfo, desk.info);
    }

    Component.onCompleted: apply()
    Connections {
        target: CalendarLink
        function onInfoChanged() {
            desk.apply();
        }
    }
    Component.onDestruction: CalendarLink.info = FakeCalendar.calendarInfo

    SceneWindow {
        width: desk.winW
        height: desk.winH
        x: desk.areaX + (desk.areaW - width) / 2
        y: desk.areaY + (desk.areaH - height) / 2
        active: true
        floating: true

        CalendarWindowPage {
            margin: 0
            winW: desk.winW
            winH: desk.winH
            view: desk.view
            sidebar: desk.sidebar
        }
    }
}
