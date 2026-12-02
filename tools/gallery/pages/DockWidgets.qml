import QtQuick
import "../shell/core"
import "../shell/designs/minimal"

// The widgets in a column like the user's (DP-2, 1440 high, the
// right edge, a panel, spaced): the calendar's week view on top, weather
// (the default tiles + curve, live fake weather), media at the
// bottom (the default app look + bubbles). Left Spectra's own player,
// right a browser without a length and without previous (Zen
// on youtube.com, the cover grows into the kept extras' place).
Page {
    id: page

    Component.onCompleted: FakeMusic.use({})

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
    FakePlayer {
        id: zen
        identity: "Mozilla zen"
        desktopEntry: "zen"
        dbusName: "org.mpris.MediaPlayer2.firefox.instance_1_96"
        metadata: ({
                "xesam:url": "https://www.youtube.com/watch?v=x"
            })
        trackTitle: "Does Iron + Diamond = Steel? The surprising chemistry of alloys"
        trackArtist: "Alec Steele"
        trackAlbum: ""
        trackArtUrl: "file://" + FakeMusic.cover(3)
        lengthSupported: false
        length: 0
        position: 129
        canGoPrevious: false
    }

    readonly property var sections: [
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

    Row {
        spacing: Look.space.xl

        DockScreen {
            label: "DP-2 column: Spectra's player"
            screenW: 760
            screenH: 1440
            bar: ""
            player: own
            players: [own, zen]
            calendarView: "week"
            sections: page.sections
        }
        DockScreen {
            label: "DP-2 column: Zen on youtube.com (no length, no previous)"
            screenW: 760
            screenH: 1440
            bar: ""
            player: zen
            players: [zen, own]
            calendarView: "week"
            sections: page.sections
        }
    }
}
