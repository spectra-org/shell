import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// The music library narrow (at the drawer's 560 × 880): Home
// (shelves), an album page with the track menu, the queue sheet, now
// playing; grid home under them.
Page {
    Component.onCompleted: FakeMusic.use({})

    component Drawer: Surface {
        id: d
        property var stack: [
            {
                view: "home"
            }
        ]
        property alias nowOpen: content.nowOpen
        property alias queueOpen: content.queueOpen
        property alias menuTrack: content.menuTrack
        property alias menuAt: content.menuAt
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
            router.stack: d.stack
        }
    }

    Column {
        spacing: Look.space.xl

        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Home · H1 shelves"
                }
                Drawer {}
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Album page · track menu"
                }
                Drawer {
                    stack: [
                        {
                            view: "albums",
                            sort: "newest"
                        },
                        {
                            view: "album",
                            id: "al-1",
                            name: "Glass Harbour",
                            crumb: "Albums · Newest"
                        }
                    ]
                    menuTrack: FakeMusic.glassTracks[4]
                    menuAt: Qt.point(520, 560)
                }
            }
        }
        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Queue sheet"
                }
                Drawer {
                    stack: [
                        {
                            view: "albums",
                            sort: "newest"
                        },
                        {
                            view: "album",
                            id: "al-1",
                            name: "Glass Harbour",
                            crumb: "Albums · Newest"
                        }
                    ]
                    queueOpen: true
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Now playing · NP1"
                }
                Drawer {
                    nowOpen: true
                }
            }
        }
    }
}
