import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// Edit mode: in place (section frames, the playlist section's
// options open, "+ Add section", pages with handles and eyes, the panel's
// chips), the side sheet (Home tab, one section open); the look menu.
Page {
    Component.onCompleted: FakeMusic.use({
        layout: {
            ed1: FakeMusic.layout({}),
            ed2: FakeMusic.layout({
                edit: "sheet"
            }),
            look: FakeMusic.layout({})
        }
    })

    Column {
        spacing: Look.space.xl

        Label {
            role: "label"
            text: "ED1 in place · section options"
        }
        MusicAppWin {
            place: "ed1"
            app.editing: true
            app.optionsFor: "h3"
            app.optionsAt: Qt.point(860, 560)
        }
        Label {
            role: "label"
            text: "ED2 side sheet"
        }
        MusicAppWin {
            id: ed2
            place: "ed2"
            app.editing: true
        }
        Label {
            role: "label"
            text: "The look menu"
        }
        MusicAppWin {
            place: "look"
            app.lookOpen: true
        }
    }
}
