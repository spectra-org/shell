import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// The music app at the app window's 1400 × 900: sidebar with
// your playlists, Home made of sections (a shelf, a list of songs, a
// playlist, a grid), right panel with Up next | Lyrics.
Page {
    Component.onCompleted: FakeMusic.use({
        layout: {
            a: FakeMusic.layout({}),
            b: FakeMusic.layout({
                tab: "lyrics"
            })
        }
    })

    Column {
        spacing: Look.space.xl

        Label {
            role: "label"
            text: "NAV2 sidebar + PN1 panel (Up next) · Home"
        }
        MusicAppWin {
            place: "a"
        }
        Label {
            role: "label"
            text: "PN1 · the Lyrics tab (LY1), Albums"
        }
        MusicAppWin {
            place: "b"
            app.router.stack: [
                {
                    view: "albums"
                }
            ]
        }
    }
}
