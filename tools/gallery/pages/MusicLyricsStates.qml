import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// Lyrics states: plain lyrics ("Not synced") in the panel and the cover
// look, the strip with plain lyrics; then no lyrics (empty states, the dimmed
// button).
Page {
    Component.onCompleted: FakeMusic.use({
        lyrics: "plain",
        layout: {
            p: FakeMusic.layout({
                tab: "lyrics"
            }),
            c: FakeMusic.layout({
                lyrics: "cover"
            }),
            s: FakeMusic.layout({
                lyrics: "strip"
            })
        }
    })

    Column {
        spacing: Look.space.xl

        Label {
            role: "label"
            text: "Plain lyrics · PN1 Lyrics tab"
        }
        MusicAppWin {
            place: "p"
        }
        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Plain · LY1"
                }
                MusicAppWin {
                    place: "c"
                    width: 560
                    height: 880
                    app.nowOpen: true
                    app.lyricsOpen: true
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Plain · LY3 strip"
                }
                MusicAppWin {
                    place: "s"
                    width: 560
                    height: 880
                    app.nowOpen: true
                }
            }
        }
    }
}
