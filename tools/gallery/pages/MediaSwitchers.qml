pragma ComponentBehavior: Bound

import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"

// Player switchers (inside the cover look): per
// switcher docked with Spectra's own player and four players, docked with
// Firefox shown (header with its list open), floating with Spectra; then each
// in the app and lyrics looks, floating.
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
        trackTitle: "Does Iron + Diamond = Steel?"
        trackArtist: "Alec Steele"
        isPlaying: false
    }

    readonly property var all: [own, firefox, spotify, zen]

    Column {
        spacing: Look.space.xl

        Repeater {
            model: ["header", "tabs", "bubbles"]

            Column {
                id: swRow
                required property string modelData
                spacing: Look.space.sm

                Label {
                    role: "title"
                    text: swRow.modelData
                }
                Row {
                    spacing: Look.space.xl

                    DockStrip {
                        MediaWidgetContent {
                            width: CalendarLook.width.m
                            look: "cover"
                            switcher: swRow.modelData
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
                            look: "cover"
                            switcher: swRow.modelData
                            player: firefox
                            players: page.all
                            streams: [page.stream(0.8)]
                            listOpen: swRow.modelData === "header"
                            color: "transparent"
                            floating: false
                            bordered: false
                            radius: 0
                        }
                    }
                    MediaWidgetContent {
                        width: 360
                        look: "cover"
                        switcher: swRow.modelData
                        player: own
                        players: page.all
                        streams: [page.stream(0.6)]
                    }
                    MediaWidgetContent {
                        width: 360
                        look: "app"
                        switcher: swRow.modelData
                        player: firefox
                        players: page.all
                        streams: [page.stream(0.8)]
                    }
                    MediaWidgetContent {
                        width: 360
                        look: "lyrics"
                        switcher: swRow.modelData
                        player: own
                        players: page.all
                        streams: [page.stream(0.6)]
                    }
                }
            }
        }
    }
}
