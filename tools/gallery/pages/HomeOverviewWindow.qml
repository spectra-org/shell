import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/home"

// The home overview as an app window (`[overview] place = "window"`): the
// room sidebar, the overview and a room (Bedroom). Fake
// house (FakeHome).
Page {
    id: page

    readonly property var info: FakeHome.info(true)

    Row {
        spacing: Look.space.xl

        Repeater {
            model: [
                {
                    label: "HO1 window · overview",
                    room: ""
                },
                {
                    label: "HO1 window · Bedroom",
                    room: "bedroom"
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
                    Component.onCompleted: Cells.add(c.modelData.label, this)
                    width: HomeLook.windowSize.w
                    height: HomeLook.windowSize.h
                    color: Look.surfaceColor("normal")

                    HomeOverview {
                        anchors.fill: parent
                        place: "window"
                        info: page.info
                        room: c.modelData.room
                    }
                }
            }
        }
    }
}
