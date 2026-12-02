import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// Audiobook detail pages (mockup MusicAudiobooks): a book not playing
// (hero, series bar, finished
// chapters folded, the current one with its bar), an author (photo,
// description, series, books), a series (stack, segments, books in order).
Page {
    Component.onCompleted: FakeMusic.use({
        abs: true,
        player: false,
        layout: {
            a: FakeMusic.layout({}),
            b: FakeMusic.layout({}),
            c: FakeMusic.layout({})
        }
    })

    Column {
        spacing: Look.space.xl

        Label {
            role: "label"
            text: "BP1 · a book (in progress, not playing)"
        }
        MusicAppWin {
            place: "a"
            app.router.stack: [
                {
                    view: "books"
                },
                {
                    view: "book",
                    id: "abs:b1",
                    crumb: "Hörbücher"
                }
            ]
        }
        Label {
            role: "label"
            text: "AB1 · an author"
        }
        MusicAppWin {
            place: "b"
            app.router.stack: [
                {
                    view: "book_authors"
                },
                {
                    view: "author",
                    id: "abs:au2",
                    name: "Elsbeth Marrow",
                    crumb: "Authors"
                }
            ]
        }
        Label {
            role: "label"
            text: "AB1 · a series"
        }
        MusicAppWin {
            place: "c"
            app.router.stack: [
                {
                    view: "book_series"
                },
                {
                    view: "series",
                    id: "abs:se1",
                    name: "Saltmarsh Chronicles",
                    crumb: "Series"
                }
            ]
        }
        Label {
            role: "label"
            text: "AB1 · a series, Change order (086 addendum round 2)"
        }
        MusicAppWin {
            place: "c"
            app.router.stack: [
                {
                    view: "book_series"
                },
                {
                    view: "series",
                    id: "abs:se1",
                    name: "Saltmarsh Chronicles",
                    crumb: "Series",
                    arrange: true
                }
            ]
        }
    }
}
