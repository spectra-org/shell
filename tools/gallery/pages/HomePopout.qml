import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/home"

// The home popout ("Popout · today/later") beside a bar edge with the
// home entry: today (LumeHub with effects, Desk lamp, Ceiling off, the
// LumeHub scene select) and later (+ facts, the thermostat). Fake rooms.
Page {
    id: page

    readonly property var cases: [
        {
            label: "today",
            info: FakeHome.info(false),
            h: 640
        },
        {
            label: "later",
            info: FakeHome.info(true),
            h: 860
        },
        {
            label: "RS1 on Living room",
            info: FakeHome.info(false),
            h: 860,
            room: "living_room"
        },
        {
            label: "RS1 room menu",
            info: FakeHome.info(false),
            h: 640,
            menu: true
        },
        {
            label: "long names: Basement storage room from Upstairs guest bedroom",
            info: FakeHome.info(false, {
                hereName: "Upstairs guest bedroom"
            }),
            h: 640,
            room: "storage"
        },
        {
            label: "long names: Living room",
            info: FakeHome.info(false, {
                hereName: "Upstairs guest bedroom"
            }),
            h: 640,
            room: "living_room"
        }
    ]

    Row {
        spacing: Look.space.xl

        Repeater {
            model: page.cases

            Column {
                id: c
                required property var modelData
                spacing: Look.space.sm

                Label {
                    role: "caption"
                    text: c.modelData.label
                }

                Rectangle {
                    width: Look.barWidth + 2 * Look.barMargin + Look.barPopoutMaxWidth + Look.space.lg
                    height: c.modelData.h
                    radius: Look.radiusSmall
                    color: Look.barFloating ? Theme.surface : Theme.secondaryContainer
                    clip: true

                    Surface {
                        id: bar
                        x: Look.barMargin
                        y: Look.barMargin
                        width: Look.barWidth
                        height: parent.height - 2 * Look.barMargin
                        level: Look.barLevel
                        radius: Look.barFloating ? Look.radiusFull : 0

                        HomeBarEntry {
                            id: entry
                            width: parent.width
                            y: parent.height - 160
                            info: c.modelData.info
                        }
                    }

                    BarPopoutBody {
                        x: Look.barWidth + 2 * Look.barMargin
                        width: parent.width - Look.barWidth - 2 * Look.barMargin
                        height: parent.height
                        shown: true
                        anchorY: bar.y + entry.y + entry.height / 2
                        content: Component {
                            HomePopoutContent {
                                id: pc
                                info: c.modelData.info
                                room: c.modelData.room ?? ""

                                Timer {
                                    interval: 200
                                    running: c.modelData.menu === true
                                    onTriggered: pc.children[0].toggle()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
