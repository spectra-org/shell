import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// Search: an empty field shows the recent searches (newest first, ×
// each, Clear all); a typed one the results.
Page {
    Component.onCompleted: FakeMusic.use({
        layout: {
            a: FakeMusic.layout({}),
            b: FakeMusic.layout({})
        }
    })

    Column {
        spacing: Look.space.xl

        Label {
            role: "label"
            text: "Search · recent searches (empty field)"
        }
        MusicAppWin {
            place: "a"
            app.router.stack: [
                {
                    view: "search"
                }
            ]
        }
        Label {
            role: "label"
            text: "Search · results"
        }
        MusicAppWin {
            place: "b"
            app.router.stack: [
                {
                    view: "search",
                    query: "harbour"
                }
            ]
        }
    }
}
