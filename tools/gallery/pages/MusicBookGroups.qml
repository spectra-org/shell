import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// Audiobook authors, series and collections (the server's metadata): the
// Authors list with images and counts, an author's books with
// the description and the series, a series with "1 of 2 finished".
Page {
    Component.onCompleted: FakeMusic.use({
        abs: true,
        player: false,
        spokenInfo: {
            books: 8,
            shows: 2,
            collections: 1
        },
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
            text: "Audiobooks · Authors (images, counts) · Collections in the sidebar"
        }
        MusicAppWin {
            place: "a"
            app.router.stack: [
                {
                    view: "book_authors"
                }
            ]
        }
        Label {
            role: "label"
            text: "An author: description, series chips, books"
        }
        MusicAppWin {
            place: "b"
            app.router.stack: [
                {
                    view: "book_authors"
                },
                {
                    view: "books",
                    author: "Elsbeth Marrow",
                    group: "abs:au2",
                    name: "Elsbeth Marrow",
                    crumb: "Authors"
                }
            ]
        }
        Label {
            role: "label"
            text: "A series: in order, finished count and time"
        }
        MusicAppWin {
            place: "c"
            app.router.stack: [
                {
                    view: "book_series"
                },
                {
                    view: "books",
                    series: "Saltmarsh Chronicles",
                    group: "abs:se1",
                    name: "Saltmarsh Chronicles",
                    crumb: "Series"
                }
            ]
        }
    }
}
