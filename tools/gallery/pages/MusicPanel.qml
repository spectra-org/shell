import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// Where now playing lives: bottom bar, bottom bar after a click (full
// screen), bar and panel.
Page {
    Component.onCompleted: FakeMusic.use({
        layout: {
            bar: FakeMusic.layout({
                nowPlaying: "bar"
            }),
            full: FakeMusic.layout({
                nowPlaying: "bar"
            }),
            both: FakeMusic.layout({
                nowPlaying: "bar+panel"
            })
        }
    })

    Column {
        spacing: Look.space.xl

        Label {
            role: "label"
            text: "PN2 bottom bar"
        }
        MusicAppWin {
            place: "bar"
        }
        Label {
            role: "label"
            text: "PN2 · now playing full screen (Lyrics tab)"
        }
        MusicAppWin {
            place: "full"
            app.nowOpen: true
            app.fullTab: "lyrics"
        }
        Label {
            role: "label"
            text: "PN3 bar + panel"
        }
        MusicAppWin {
            place: "both"
        }
    }
}
