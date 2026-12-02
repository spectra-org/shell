import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// Keys: the cheat sheet (?) in the app window and in the drawer's
// width (one column, scrolls), and the hint while a chord waits (G then …).
Page {
    Component.onCompleted: FakeMusic.use({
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
            text: "Cheat sheet (?) · app window"
        }
        MusicAppWin {
            place: "a"
            app.keys.sheetOpen: true
        }
        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Cheat sheet · drawer width"
                }
                MusicAppWin {
                    place: "b"
                    width: MusicLook.drawer.w
                    height: MusicLook.drawer.h
                    app.keys.sheetOpen: true
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Chord hint (G pressed)"
                }
                MusicAppWin {
                    place: "c"
                    width: 900
                    height: MusicLook.drawer.h
                    app.keys.pending: "g"
                }
            }
        }
    }
}
