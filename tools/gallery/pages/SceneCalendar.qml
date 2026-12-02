import QtQuick

// The main monitor with the calendar window floating (1536 x 864): the
// week, the Dentist selected (CalendarWindowPage).
SceneDesk {
    id: desk

    dock: false

    SceneWindow {
        width: 1536
        height: 864
        x: desk.areaX + (desk.areaW - width) / 2
        y: desk.areaY + (desk.areaH - height) / 2
        active: true
        floating: true

        CalendarWindowPage {
            margin: 0
            winW: 1536
            winH: 864
            view: "week"
            select: "Dentist"
        }
    }
}
