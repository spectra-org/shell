import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// The media widget with Spectra's own player playing a book (without speed
// and sleep): AW1 (default) the seek over the current chapter (its elapsed
// and what is left), the book's line in the strip band, the chapter row
// without its time left; skip back and forward in place of previous and
// next; the same height as another player. Then the other
// `[media.widget] spoken_bar` values: "book" (AW0, ticks), "plain" (AW2),
// "marked" (AW4); "auto" (AW3) is "book" up to 20 chapters, else AW1.
Page {
    Component.onCompleted: FakeMusic.use({
        spoken: "book"
    })

    FakePlayer {
        id: book
        identity: "Spectra"
        dbusName: "org.mpris.MediaPlayer2.spectra"
        trackTitle: "The Cartographer's Daughter"
        trackArtist: "Elsbeth Marrow"
        trackAlbum: "Saltmarsh Chronicles"
        trackArtUrl: "file://" + FakeMusic.cover(3)
        position: 18527
        length: 42480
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
                text: "Widget · a book (AW1, default)"
            }
            MediaWidgetContent {
                width: 360
                player: book
            }
            Label {
                role: "label"
                text: "Widget · another player (same height)"
            }
            MediaWidgetContent {
                width: 360
                player: spotify
            }
        }
        Column {
            spacing: Look.space.sm
            Label {
                role: "label"
                text: "spoken_bar = \"book\" (AW0, ticks)"
            }
            MediaWidgetContent {
                width: 360
                player: book
                spokenBar: "book"
            }
            Label {
                role: "label"
                text: "spoken_bar = \"plain\" (AW2)"
            }
            MediaWidgetContent {
                width: 360
                player: book
                spokenBar: "plain"
            }
        }
        Column {
            spacing: Look.space.sm
            Label {
                role: "label"
                text: "spoken_bar = \"marked\" (AW4)"
            }
            MediaWidgetContent {
                width: 360
                player: book
                spokenBar: "marked"
            }
            Label {
                role: "label"
                text: "AW1 · look \"cover\" (book % in the row)"
            }
            MediaWidgetContent {
                width: 360
                player: book
                look: "cover"
            }
        }
    }
}
