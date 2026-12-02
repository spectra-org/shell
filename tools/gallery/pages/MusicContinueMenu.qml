import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// A show oldest first (its order chip, Play
// continues the series) with an episode's menu open (Remove from Continue
// listening, Mark finished, Mark as not started); Home's Continue listening
// (podcasts one entry per show) with a book's menu open.
Page {
    Component.onCompleted: FakeMusic.use({
        abs: true,
        player: false,
        layout: {
            a: FakeMusic.layout({}),
            b: FakeMusic.layout({})
        }
    })

    Column {
        spacing: Look.space.xl

        Label {
            role: "label"
            text: "A show, oldest first · an episode in progress: its menu"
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
            app.spokenMenu: ({
                    item: FakeSpoken.harbourEpisodes[2],
                    from: "show"
                })
            app.spokenMenuAt: Qt.point(1180, 560)
        }
        Label {
            role: "label"
            text: "Home · Continue listening (one per show) · a book's menu"
        }
        MusicAppWin {
            place: "b"
            app.spokenMenu: ({
                    item: FakeSpoken.daughter,
                    from: "continue"
                })
            app.spokenMenuAt: Qt.point(560, 330)
        }
    }
}
