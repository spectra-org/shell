import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// An episode playing (no chapters): the panel ends under the controls
// (no Up next, `spoken_panel = "chapters"`); the same panel with
// "chapters+queue" (Up next | Lyrics); bar + panel without the title
// (`panel_head = "none"`) and with it ("title"); narrow now playing
// without the up next foot, and the Queue sheet's empty state.
Page {
    Component.onCompleted: FakeMusic.use({
        spoken: "episode",
        layout: {
            a: FakeMusic.layout({}),
            b: FakeMusic.layout({
                nowPlaying: "bar+panel"
            }),
            c: FakeMusic.layout({
                nowPlaying: "bar+panel",
                panelHead: "title",
                spokenPanel: "chapters+queue"
            }),
            drawer: FakeMusic.layout({})
        }
    })

    component Drawer: Surface {
        id: d
        property alias nowOpen: content.nowOpen
        property alias queueOpen: content.queueOpen
        width: MusicLook.drawer.w
        height: MusicLook.drawer.h
        radius: Look.radiusLarge
        level: Look.barLevel
        floating: true
        MusicApp {
            id: content
            anchors.fill: parent
            place: "drawer"
            backdrop: d.color
        }
    }

    Column {
        spacing: Look.space.xl

        Label {
            role: "label"
            text: "An episode playing · PN1 panel, chapters only (none here)"
        }
        MusicAppWin {
            place: "a"
        }
        Label {
            role: "label"
            text: "PN3 bar + panel · panel_head none"
        }
        MusicAppWin {
            place: "b"
        }
        Label {
            role: "label"
            text: "PN3 bar + panel · panel_head title, spoken_panel chapters+queue (the older look)"
        }
        MusicAppWin {
            place: "c"
        }
        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Narrow now playing · no up next foot"
                }
                Drawer {
                    nowOpen: true
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Narrow queue sheet · no chapters"
                }
                Drawer {
                    queueOpen: true
                }
            }
        }
    }
}
