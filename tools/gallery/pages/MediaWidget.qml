import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"

// The media widget card (steady height, chips; the volume glyph and
// slider at the end of the controls row, the player's PipeWire
// streams): Spectra's own player with its extras (mpv's stream at 80 %),
// Spotify with no stream found (dimmed), Firefox with two muted tab streams,
// Zen without an MPRIS length (an empty bar, no times; its stream at 30 %),
// and nothing playing (show_idle).
Page {
    Component.onCompleted: FakeMusic.use({})

    // Fake PipeWire stream nodes (what MediaVolume reads).
    function stream(volume, muted) {
        return {
            ready: true,
            audio: {
                volume: volume,
                muted: !!muted
            }
        };
    }

    FakePlayer {
        id: own
        identity: "Spectra"
        dbusName: "org.mpris.MediaPlayer2.spectra"
        trackTitle: "Lanterns in the Shallows"
        trackArtist: "Low Tide Choir"
        trackArtUrl: "file://" + FakeMusic.cover(1)
        isPlaying: false
        position: 109
        length: 287
    }
    FakePlayer {
        id: spotify
        isPlaying: false
    }
    FakePlayer {
        id: firefox
        identity: "Firefox"
        dbusName: "org.mpris.MediaPlayer2.firefox.instance_1_84"
        trackTitle: "How tides really work"
        trackArtist: "Coastline Science"
    }
    FakePlayer {
        id: zen
        identity: "Mozilla zen"
        desktopEntry: "zen"
        dbusName: "org.mpris.MediaPlayer2.firefox.instance_1_96"
        trackTitle: "Does Iron + Diamond = Steel?"
        trackArtist: "Alec Steele"
        canGoNext: false
        canGoPrevious: false
        lengthSupported: false
        length: 0
        position: 0
    }

    readonly property var all: [firefox, own, spotify, zen]

    Column {
        spacing: Look.space.xl
        Row {
            spacing: Look.space.xl
            MediaWidgetContent {
                width: 360
                player: own
                players: all
                streams: [stream(0.8)]
            }
            MediaWidgetContent {
                width: 360
                player: spotify
                players: all
                streams: []
            }
            MediaWidgetContent {
                width: 360
                player: firefox
                players: all
                streams: [stream(0.4, true), stream(0.6, true)]
            }
        }
        Row {
            spacing: Look.space.xl
            MediaWidgetContent {
                width: 360
                player: zen
                players: all
                streams: [stream(0.3)]
            }
            MediaWidgetContent {
                width: 360
                player: null
                players: []
                streams: []
            }
        }
    }
}
