import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// Podcasts and audiobooks in the app:
// the sidebar's Podcasts and Audiobooks groups; Home with Continue
// listening (books in progress, podcasts new and unfinished) on top; the
// audiobook library; a show with its episodes.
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
            text: "LIB1 sidebar groups · Home with CL2 (a section per kind)"
        }
        MusicAppWin {
            place: "a"
        }
        Label {
            role: "label"
            text: "Audiobooks · Library (recently added)"
        }
        MusicAppWin {
            place: "b"
            app.router.stack: [
                {
                    view: "books"
                }
            ]
        }
        Label {
            role: "label"
            text: "Podcasts · a show and its episodes"
        }
        MusicAppWin {
            place: "c"
            app.router.stack: [
                {
                    view: "shows"
                },
                {
                    view: "show",
                    id: "abs:s1",
                    crumb: "Shows"
                }
            ]
        }
    }
}
