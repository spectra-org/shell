import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// Autoplay and instant mixes: the app with three suggestions queued
// after the queue (the panel's Up next: the "Autoplay" divider with its
// switch, dimmed rows), the narrow queue sheet (the autoplay button in its
// header), an album's hero with Instant mix, and a track's menu.
Page {
    Component.onCompleted: FakeMusic.use({
        autoplay: true
    })

    Column {
        spacing: Look.space.xl

        Label {
            role: "label"
            text: "App · Up next with autoplay's suggestions"
        }
        MusicAppWin {
            id: win
        }
        Row {
            spacing: Look.space.xl

            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Queue sheet · autoplay on"
                }
                Rectangle {
                    width: 440
                    height: 820
                    radius: Look.radiusLarge
                    color: Look.surfaceColor("normal")
                    MusicUpNext {
                        anchors.fill: parent
                        anchors.margins: Look.padding
                        sheet: true
                        closable: false
                    }
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Panel Up next · the divider's switch"
                }
                Rectangle {
                    width: 380
                    height: 820
                    radius: Look.radiusLarge
                    color: Look.surfaceColor("normal")
                    MusicUpNext {
                        anchors.fill: parent
                        anchors.margins: Look.padding
                        header: false
                    }
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Album hero · Instant mix (radio)"
                }
                Rectangle {
                    width: 680
                    height: 300
                    radius: Look.radiusLarge
                    color: Look.surfaceColor("normal")
                    MusicDetailPage {
                        anchors.fill: parent
                        anchors.margins: Look.padding
                        kind: "album"
                        itemId: "al-1"
                        crumb: "Albums"
                    }
                }
                Label {
                    role: "label"
                    text: "Track menu · Instant mix"
                }
                Rectangle {
                    width: 680
                    height: 300
                    radius: Look.radiusLarge
                    color: Look.surfaceColor("normal")
                    MusicTrackMenu {
                        anchors.fill: parent
                        app: QtObject {
                            property var menuTrack: FakeMusic.orbit
                            property point menuAt: Qt.point(400, 16)
                            property var router: ({
                                    page: {
                                        view: "home"
                                    }
                                })
                        }
                    }
                }
            }
        }
    }
}
