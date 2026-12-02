import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// The podcasts view (like the album page): a show
// (large hero, Play latest, Continue, chips, quiet rows with one play
// button), Shows (a grid, the unplayed count on the cover, the latest
// episode's date) and Latest episodes (grouped by week). The explicit
// filter is off here: its chip is the glyph alone.
Page {
    Component.onCompleted: FakeMusic.use({
        abs: true,
        player: false,
        spokenInfo: {
            explicit: "show",
            explicit_config: "hide",
            books: 8,
            shows: 3,
            rev: 1,
            spaces: []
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
            text: "PV1 · a show"
        }
        MusicAppWin {
            place: "a"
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
        Label {
            role: "label"
            text: "PV1 · Shows"
        }
        MusicAppWin {
            place: "b"
            app.router.stack: [
                {
                    view: "shows"
                }
            ]
        }
        Label {
            role: "label"
            text: "PV1 · Latest episodes (Unplayed)"
        }
        MusicAppWin {
            place: "c"
            app.router.stack: [
                {
                    view: "episodes"
                }
            ]
        }
    }
}
