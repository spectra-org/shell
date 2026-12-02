import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// Libraries and the explicit filter: the Audiobooks header reads "HÖRBÜCHER ⌄"
// (Hypno a separate library), its menu open; library_switch =
// "switch"; with the filter on and no podcast passing there is
// no Podcasts section; the filter's chip beside search on a spoken page.
Page {
    Component.onCompleted: FakeMusic.use({
        abs: true,
        player: false,
        spokenInfo: {
            explicit: "hide",
            explicit_config: "hide",
            books: 5,
            shows: 0,
            rev: 0,
            spaces: [
                {
                    id: "lib-hypno",
                    name: "Hypno",
                    account: "abs",
                    media: "audiobook",
                    count: 3
                }
            ]
        },
        layout: {
            a: FakeMusic.layout({}),
            m: FakeMusic.layout({}),
            b: FakeMusic.layout({
                librarySwitch: "switch",
                space: {
                    audiobook: "lib-hypno"
                }
            })
        }
    })

    Column {
        spacing: Look.space.xl

        Label {
            role: "label"
            text: "SB1 + LS1 · filter on, no podcast passes: no Podcasts section · EX2 \"Hidden\" beside search"
        }
        MusicAppWin {
            place: "a"
            app.router.stack: [
                {
                    view: "books"
                }
            ]
        }
        Label {
            role: "label"
            text: "LS1 · the library menu open"
        }
        MusicAppWin {
            place: "m"
            app.router.stack: [
                {
                    view: "books"
                }
            ]
            app.spaceMenu: "audiobook"
            app.spaceMenuAt: Qt.point(116, 316)
        }
        Label {
            role: "label"
            text: "SX1 (library_switch = \"switch\") · Hypno picked: its own Library"
        }
        MusicAppWin {
            place: "b"
            app.router.stack: [
                {
                    view: "books",
                    library: "lib-hypno",
                    name: "Hypno"
                }
            ]
        }
    }
}
