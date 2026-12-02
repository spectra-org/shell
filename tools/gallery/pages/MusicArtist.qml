import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// Item pages: an artist's albums by release type (Albums, EPs,
// Singles, Compilations, Live, Appears on; some from the daemon's
// `release`, the rest guessed) in the Albums page's grid, then its list
// look; the filter in the header: an artist's albums by name, an album's
// tracks.
Page {
    Component.onCompleted: FakeMusic.use({
        layout: {
            a: FakeMusic.layout({}),
            b: FakeMusic.layout({
                opts: {
                    albums: {
                        look: "list"
                    }
                }
            })
        }
    })

    Column {
        spacing: Look.space.xl

        Label {
            role: "label"
            text: "Artist · release sections (grid)"
        }
        MusicAppWin {
            place: "a"
            app.router.stack: [
                {
                    view: "artists"
                },
                {
                    view: "artist",
                    id: "ar-1",
                    crumb: "Artists"
                }
            ]
        }
        Row {
            spacing: Look.space.xl

            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Artist · list look, filter \"l\""
                }
                Rectangle {
                    width: 680
                    height: 820
                    radius: Look.radiusLarge
                    color: Look.surfaceColor("normal")
                    MusicDetailPage {
                        anchors.fill: parent
                        anchors.margins: Look.padding
                        kind: "artist"
                        itemId: "ar-1"
                        crumb: "Artists"
                        filter: "li"
                        app: QtObject {
                            property var layout: FakeMusic.layout({
                                opts: {
                                    albums: {
                                        look: "list"
                                    }
                                }
                            })
                        }
                    }
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Album · filter \"the\""
                }
                Rectangle {
                    width: 680
                    height: 820
                    radius: Look.radiusLarge
                    color: Look.surfaceColor("normal")
                    MusicDetailPage {
                        anchors.fill: parent
                        anchors.margins: Look.padding
                        kind: "album"
                        itemId: "al-1"
                        crumb: "Albums · Newest"
                        filter: "the"
                    }
                }
            }
        }
    }
}
