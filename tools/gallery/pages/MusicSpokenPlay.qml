import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// Playing a book and an episode (without speed and sleep): the book page
// beside the panel (the chapter as the title,
// the seek over the chapter, the book line, chapter back · skip back 30 ·
// play · skip forward 30 · chapter next, the chapters); narrow now playing
// with the chapter foot and the chapters sheet; an episode
// (skip back 15, forward 30, no chapters) in the narrow layout.
Page {
    property string spoken: "book"
    Component.onCompleted: FakeMusic.use({
        spoken: "book",
        layout: {
            a: FakeMusic.layout({
                tab: "chapters"
            }),
            b: FakeMusic.layout({}),
            drawer: FakeMusic.layout({})
        }
    })

    Column {
        spacing: Look.space.xl

        Label {
            role: "label"
            text: "A book playing · book page + PN1 panel with Chapters"
        }
        MusicAppWin {
            place: "a"
            app.router.stack: [
                {
                    view: "books"
                },
                {
                    view: "book",
                    id: "abs:b1",
                    crumb: "Library"
                }
            ]
        }
        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "The Chapters tab, narrow"
                }
                Rectangle {
                    width: 380
                    height: 760
                    radius: Look.radiusLarge
                    color: Look.surfaceColor("normal")
                    MusicNowPanel {
                        anchors.fill: parent
                        app: QtObject {
                            property var layout: ({
                                    tab: "chapters",
                                    lyrics: "cover"
                                })
                            property bool editInPlace: false
                        }
                    }
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Book page · not playing (another book)"
                }
                Rectangle {
                    width: 900
                    height: 760
                    radius: Look.radiusLarge
                    color: Look.surfaceColor("normal")
                    MusicBookPage {
                        anchors.fill: parent
                        anchors.margins: Look.padding
                        itemId: "abs:b5"
                        crumb: "Library"
                    }
                }
            }
        }
        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Narrow now playing · the chapter foot"
                }
                Drawer {
                    nowOpen: true
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Narrow · the chapters sheet"
                }
                Drawer {
                    queueOpen: true
                }
            }
        }
    }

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
}
