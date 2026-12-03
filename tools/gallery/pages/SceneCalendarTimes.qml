import QtQuick

// A close-up of the calendar window's agenda (SceneCalendarWin): its event
// times, where `time_format` shows most. A small window without the
// sidebar, whole in the picture, so no row is cut at the picture's edge.
// One page per value (the format is the calendar's config, a singleton):
// SceneCalendar24hClose, SceneCalendar12hClose. Gallery only.
//   label, info
Page {
    id: page

    property string label: ""
    property var info: ({})

    SceneCase {
        label: page.label
        crop: ({
                x: win.areaX + (win.areaW - 1216) / 2,
                y: win.areaY + (win.areaH - 684) / 2,
                w: 1216,
                h: 684
            })

        SceneCalendarWin {
            id: win
            view: "agenda"
            sidebar: false
            winW: 1120
            winH: 630
            info: page.info
        }
    }
}
