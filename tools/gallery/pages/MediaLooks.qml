pragma ComponentBehavior: Bound

import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"

// Media looks (cover and lyrics with the header switcher, app with the
// default bubbles): per look docked in a 540 px
// section with Spectra's own player (star, lyric line, up next), the same
// with Firefox (app: Zen without a length or previous; one
// height), floating with Spectra, floating with nothing playing.
Page {
    id: page

    Component.onCompleted: FakeMusic.use({})

    function stream(volume) {
        return {
            ready: true,
            audio: {
                volume: volume,
                muted: false
            }
        };
    }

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
        id: firefox
        identity: "Firefox"
        dbusName: "org.mpris.MediaPlayer2.firefox.instance_1_84"
        desktopEntry: "firefox"
        metadata: ({
                "xesam:url": "https://www.youtube.com/watch?v=x"
            })
        trackTitle: "How tides really work"
        trackArtist: "Coastline Science"
        trackArtUrl: "file://" + FakeMusic.cover(3)
        position: 194
        length: 488
    }
    FakePlayer {
        id: spotify
        isPlaying: false
    }
    FakePlayer {
        id: zen
        identity: "Mozilla zen"
        desktopEntry: "zen"
        dbusName: "org.mpris.MediaPlayer2.firefox.instance_1_96"
        metadata: ({
                "xesam:url": "https://www.youtube.com/watch?v=y"
            })
        trackTitle: "Does Iron + Diamond = Steel? The surprising chemistry of alloys"
        trackArtist: "Alec Steele"
        trackArtUrl: "file://" + FakeMusic.cover(4)
        // A page without a media session length, no previous.
        lengthSupported: false
        length: 0
        position: 129
        canGoPrevious: false
    }

    readonly property var all: [own, firefox, spotify, zen]

    Column {
        spacing: Look.space.xl

        Repeater {
            model: ["cover", "app", "lyrics"]

            Column {
                id: lookRow
                required property string modelData
                spacing: Look.space.sm

                Label {
                    role: "title"
                    text: lookRow.modelData
                }
                Row {
                    spacing: Look.space.xl

                    DockStrip {
                        MediaWidgetContent {
                            width: CalendarLook.width.m
                            look: lookRow.modelData
                            switcher: lookRow.modelData === "app" ? "bubbles" : "header"
                            player: own
                            players: page.all
                            streams: [page.stream(0.6)]
                            color: "transparent"
                            floating: false
                            bordered: false
                            radius: 0
                        }
                    }
                    DockStrip {
                        MediaWidgetContent {
                            width: CalendarLook.width.m
                            look: lookRow.modelData
                            switcher: lookRow.modelData === "app" ? "bubbles" : "header"
                            player: lookRow.modelData === "app" ? zen : firefox
                            players: page.all
                            streams: [page.stream(0.8)]
                            color: "transparent"
                            floating: false
                            bordered: false
                            radius: 0
                        }
                    }
                    MediaWidgetContent {
                        width: 360
                        look: lookRow.modelData
                        switcher: lookRow.modelData === "app" ? "bubbles" : "header"
                        player: own
                        players: page.all
                        streams: [page.stream(0.6)]
                    }
                    MediaWidgetContent {
                        width: 360
                        look: lookRow.modelData
                        switcher: lookRow.modelData === "app" ? "bubbles" : "header"
                        player: null
                        players: []
                        streams: []
                    }
                }
            }
        }
    }
}
