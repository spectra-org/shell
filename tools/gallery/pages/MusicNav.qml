import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// The music app's navigation: rail, tabs (both with the right panel),
// the collapsed sidebar, bottom bar in a narrow place (560 × 880).
Page {
    Component.onCompleted: FakeMusic.use({
        layout: {
            rail: FakeMusic.layout({
                nav: "rail"
            }),
            tabs: FakeMusic.layout({
                nav: "tabs"
            }),
            narrow: FakeMusic.layout({}),
            lib: FakeMusic.layout({})
        }
    })

    Column {
        spacing: Look.space.xl

        Label {
            role: "label"
            text: "NAV1 rail"
        }
        MusicAppWin {
            place: "rail"
        }
        Label {
            role: "label"
            text: "NAV3 tabs"
        }
        MusicAppWin {
            place: "tabs"
        }
        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "NAV4 · 560 × 880 (drawer, dock, widget)"
                }
                MusicAppWin {
                    place: "narrow"
                    width: 560
                    height: 880
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "NAV4 · Library"
                }
                MusicAppWin {
                    place: "lib"
                    width: 560
                    height: 880
                    app.router.stack: [
                        {
                            view: "library"
                        }
                    ]
                }
            }
        }
    }
}
