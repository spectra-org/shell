import QtQuick

// A close-up of the calendar window's agenda (SceneCalendarWin): its event
// times, where `time_format` shows most. One page per value (the format is
// the calendar's config, a singleton): SceneCalendar24hClose,
// SceneCalendar12hClose. Gallery only.
//   label, info
Page {
    id: page

    property string label: ""
    property var info: ({})

    SceneCase {
        label: page.label
        crop: ({
                x: 500,
                y: 170,
                w: 480,
                h: 270
            })

        SceneCalendarWin {
            view: "agenda"
            info: page.info
        }
    }
}
