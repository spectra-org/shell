import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/modules/music"

// The DP-2 column (as DockWidgets) while sharing: the calendar is busy, the
// music without titles (both as their services answer, FakeServices), and
// its "sharing" chip stays out of the dock.
Page {
    readonly property var galleryState: FakeModes.sharing({}, {})

    Component.onCompleted: FakeMusic.use({})

    FakePlayer {
        id: own
        identity: "Spectra"
        dbusName: "org.mpris.MediaPlayer2.spectra"
        trackTitle: Music.hidden ? "" : "Lanterns in the Shallows"
        trackArtist: Music.hidden ? "" : "Low Tide Choir"
        trackAlbum: Music.hidden ? "" : "Glass Harbour"
        trackArtUrl: Music.hidden ? "" : "file://" + FakeMusic.cover(1)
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
