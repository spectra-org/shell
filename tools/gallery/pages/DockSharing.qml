import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/modules/calendar"

// The DP-2 column (as DockWidgets) while sharing: the calendar is busy,
// and its "sharing" chip stays out of the dock.
Page {
    Component.onCompleted: {
        FakeMusic.use({});
        CalendarLink.info = Object.assign({}, Fake.calendarInfo, {
            private: "busy"
        });
    }
    Component.onDestruction: CalendarLink.info = Fake.calendarInfo

    FakePlayer {
        id: own
        identity: "Spectra"
        dbusName: "org.mpris.MediaPlayer2.spectra"
        trackTitle: "Lanterns in the Shallows"
        trackArtist: "Low Tide Choir"
        trackAlbum: "Glass Harbour"
        trackArtUrl: "file://" + FakeMusic.cover(1)
        isPlaying: false
        position: 109
        length: 287
    }

    DockScreen {
        label: "DP-2 column while sharing: calendar busy, no sharing chip"
        screenW: 760
        screenH: 1440
        bar: ""
        player: own
        calendarView: "week"
        sections: [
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
    }
}
