import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// No cover (no vinyl for a book, series or show without
// art): a book without a cover playing (hero, now playing panel, queue),
// Shows with one show without art, and the media widget with it.
Page {
    Component.onCompleted: FakeMusic.use({
        abs: true,
        spoken: "bare",
        layout: {
            a: FakeMusic.layout({}),
            b: FakeMusic.layout({})
        }
    })

    FakePlayer {
        id: own
        identity: "Spectra"
        dbusName: "org.mpris.MediaPlayer2.spectra"
        trackTitle: "Nine Nights on the Night Train"
        trackArtist: "Theo Brannigan"
        trackArtUrl: ""
        position: 1200
        length: 27840
    }

    Column {
        spacing: Look.space.xl

        Label {
            role: "label"
            text: "PH2 · a book without art: hero, now playing, queue"
        }
        MusicAppWin {
            place: "a"
            app.router.stack: [
                {
                    view: "books"
                },
                {
                    view: "book",
                    id: "abs:b8",
                    crumb: "Hörbücher"
                }
            ]
        }
        Label {
            role: "label"
            text: "PH2 · a show without art"
        }
        MusicAppWin {
            place: "b"
            app.router.stack: [
                {
                    view: "shows"
                }
            ]
        }
        Label {
            role: "label"
            text: "PH2 · the media widget"
        }
        MediaWidgetContent {
            width: 360
            player: own
        }
    }
}
