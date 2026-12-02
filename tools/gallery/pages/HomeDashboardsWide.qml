import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/home"

// HA's dashboards in a wide overview window:
// Garden, Music as the user has it, Music playing at 1920×1080: the
// sections grid centred, one section at most HomeLook.boardColumnMax.
Page {
    id: page

    readonly property var info: FakeHome.info(true)
    readonly property var size: ({
            w: 1920,
            h: 1080
        })

    Grid {
        columns: 1
        spacing: Look.space.xl

        Repeater {
            model: [
                {
                    label: "Wide window · Garden",
                    board: "dashboard-garden"
                },
                {
                    label: "Wide window · Music (one section)",
                    board: "music"
                },
                {
                    label: "Wide window · Music playing",
                    board: "music-playing"
                }
            ]

            Column {
                id: c
                required property var modelData
                spacing: Look.space.sm

                Label {
                    role: "caption"
                    text: c.modelData.label
                }
                Rectangle {
                    width: page.size.w
                    height: page.size.h
                    color: Look.surfaceColor("normal")

                    HomeOverview {
                        anchors.fill: parent
                        place: "window"
                        info: page.info
                        room: ""
                        board: c.modelData.board
                    }
                }
            }
        }
    }
}
