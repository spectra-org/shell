import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// Audiobooks (mockup MusicAudiobooks): the Library (count
// line, Continue strip, state chips with counts, sort chip, tiles with the
// state line under the cover, a placeholder for books without art), Authors (round
// photos or initials), Series (stacked covers, segments), Collections.
Page {
    Component.onCompleted: FakeMusic.use({
        abs: true,
        player: false,
        spokenInfo: {
            books: 9,
            shows: 3,
            collections: 2
        },
        layout: {
            a: FakeMusic.layout({}),
            b: FakeMusic.layout({}),
            c: FakeMusic.layout({}),
            d: FakeMusic.layout({})
        }
    })

    Column {
        spacing: Look.space.xl

        Label {
            role: "label"
            text: "AB1 · Library"
        }
        MusicAppWin {
            place: "a"
            app.router.stack: [
                {
                    view: "books"
                }
            ]
        }
        Label {
            role: "label"
            text: "AB1 · Authors"
        }
        MusicAppWin {
            place: "b"
            app.router.stack: [
                {
                    view: "book_authors"
                }
            ]
        }
        Label {
            role: "label"
            text: "AB1 · Series"
        }
        MusicAppWin {
            place: "c"
            app.router.stack: [
                {
                    view: "book_series"
                }
            ]
        }
        Label {
            role: "label"
            text: "AB1 · Collections"
        }
        MusicAppWin {
            place: "d"
            app.router.stack: [
                {
                    view: "book_collections"
                }
            ]
        }
    }
}
