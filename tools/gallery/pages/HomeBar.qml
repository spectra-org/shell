import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/platform"
import "../shell/designs/minimal/home"

// The bar's home entry: chip today (the glyph alone: nothing
// tied to the lights) and later (the room's 21°), glyph, and the
// icon option. Fake rooms (FakeHome), no service.
Page {
    id: page

    readonly property var cases: [
        {
            label: "HM1 today",
            info: FakeHome.info(false)
        },
        {
            label: "HM1 later",
            info: FakeHome.info(true)
        },
        {
            label: "HM2",
            info: FakeHome.info(true, {
                look: "glyph"
            })
        },
        {
            label: "icon = \"emoji_objects\"",
            info: FakeHome.info(false, {
                icon: "emoji_objects"
            })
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
                    width: Look.barWidth + 2 * Look.barMargin + Look.space.xl
                    height: 280
                    radius: Look.radiusSmall
                    color: Look.barFloating ? Theme.surface : Theme.secondaryContainer
                    clip: true

                    Surface {
                        x: Look.barMargin
                        y: Look.barMargin
                        width: Look.barWidth
                        height: parent.height - 2 * Look.barMargin
                        level: Look.barLevel
                        radius: Look.barFloating ? Look.radiusFull : 0

                        Column {
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: Look.barPadding
                            width: parent.width
                            spacing: Look.barGap

                            HomeBarEntry {
                                width: parent.width
                                info: c.modelData.info
                            }
                            ViewSlot {
                                view: "clock"
                                slot: "bar"
                                width: parent.width
                                cfg: ({
                                        format: "hh\nmm"
                                    })
                            }
                        }
                    }
                }
            }
        }
    }
}
