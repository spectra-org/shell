import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/home"

// The home overview: the panel (default) on the grid and
// on a room (Living room), the drawer on the grid and on a room. Fake
// house (FakeHome: Office here, Living room, Bedroom, Kitchen, Bathroom
// with sensors only, Basement storage room; two people, four scenes, house power).
Page {
    id: page

    readonly property var info: FakeHome.info(true)

    Column {
        spacing: Look.space.xl

        Row {
            spacing: Look.space.xl

            Repeater {
                model: [
                    {
                        label: "HO2 panel · overview",
                        room: ""
                    },
                    {
                        label: "HO2 panel · Living room",
                        room: "living_room"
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
                    Surface {
                        width: HomeLook.overviewSize.w
                        height: HomeLook.overviewSize.h
                        radius: Look.radiusLarge
                        floating: true

                        HomeOverview {
                            anchors.fill: parent
                            place: "panel"
                            info: page.info
                            room: c.modelData.room
                        }
                    }
                }
            }
        }

        Row {
            spacing: Look.space.xl

            Repeater {
                model: [
                    {
                        label: "HO3 drawer · overview",
                        room: ""
                    },
                    {
                        label: "HO3 drawer · Living room",
                        room: "living_room"
                    },
                    {
                        label: "HO3 drawer · Bathroom (sensors only)",
                        room: "bathroom"
                    }
                ]

                Column {
                    id: d
                    required property var modelData
                    spacing: Look.space.sm

                    Label {
                        role: "caption"
                        text: d.modelData.label
                    }
                    Surface {
                        width: HomeLook.drawerWidth
                        height: 900
                        radius: Look.radiusLarge
                        level: Look.barLevel
                        floating: true

                        HomeOverview {
                            anchors.fill: parent
                            place: "drawer"
                            info: page.info
                            room: d.modelData.room
                        }
                    }
                }
            }
        }
    }
}
