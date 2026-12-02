import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/home"

// HA's dashboards in the overview window: the generated Lights page,
// Garden (masonry: tiles, a
// brightness tile, rendered template cards, a quiet placeholder), Music
// as the user has it (one section: an idle player without a cover, two
// mini players off, a select) and Music playing (two sections, template
// cards, grid_options widths). Fake house (FakeHome). HomeDashboardsWide:
// Garden and Music in a wide window.
Page {
    id: page

    readonly property var info: FakeHome.info(true)

    Grid {
        columns: 2
        spacing: Look.space.xl

        Repeater {
            model: [
                {
                    label: "DB1 · Lights (generated)",
                    board: "spectra:lights"
                },
                {
                    label: "DB1 + DR2 · Garden (masonry)",
                    board: "dashboard-garden"
                },
                {
                    label: "DB1 + DR2 · Music (sections, one section: idle, players off)",
                    board: "music"
                },
                {
                    label: "DB1 + DR2 · Music playing (two sections, template cards, grid_options)",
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
                    width: HomeLook.windowSize.w
                    height: HomeLook.windowSize.h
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
