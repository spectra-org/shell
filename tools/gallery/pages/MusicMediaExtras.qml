import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// The media widget with Spectra's own player and its extras: star,
// shuffle, the library button, up next. Beside them
// another player, unchanged.
Page {
    Component.onCompleted: FakeMusic.use({})

    FakePlayer {
        id: own
        identity: "Spectra"
        dbusName: "org.mpris.MediaPlayer2.spectra"
        trackTitle: "Lanterns in the Shallows"
        trackArtist: "Low Tide Choir"
        trackAlbum: "Glass Harbour"
        trackArtUrl: "file://" + FakeMusic.cover(1)
        position: 109
        length: 287
    }
    FakePlayer {
        id: spotify
    }

    Row {
        spacing: Look.space.xl

        Column {
            spacing: Look.space.sm
            Label {
                role: "label"
                text: "Widget · own player"
            }
            MediaWidgetContent {
                width: 360
                player: own
            }
            Label {
                role: "label"
                text: "Widget · another player"
            }
            MediaWidgetContent {
                width: 360
                player: spotify
            }
        }
    }
}
