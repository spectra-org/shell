import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/home"

// Light cards on the popout's surface: colour with effects, the
// colour picker open, the effect list open, warm white, on without
// dimming, off, unavailable; the widget's off card with its controls
// (steady); a plain on/off lamp and a switch with their plugs' watts
// (Living room). Fake lights.
Page {
    id: page

    function withProps(e, extra) {
        return Object.assign({}, e, extra);
    }

    Row {
        spacing: Look.space.xl

        Surface {
            width: HomeLook.popoutWidth + 2 * Look.padding
            height: left.implicitHeight + 2 * Look.padding
            level: Look.barLevel
            radius: Look.radiusLarge

            Column {
                id: left
                x: Look.padding
                y: Look.padding
                width: HomeLook.popoutWidth
                spacing: Look.spacing

                HomeLightCard {
                    width: parent.width
                    entity: FakeHome.lumehub
                }
                HomeLightCard {
                    width: parent.width
                    entity: page.withProps(FakeHome.lumehub, {
                        color: "#8aadf4",
                        effect: "None",
                        brightness: 100
                    })
                    picking: true
                }
                HomeDropdown {
                    width: parent.width
                    text: "Effect: None"
                    options: FakeHome.lumehub.effects
                    current: ""
                    open: true
                }
            }
        }

        Surface {
            width: HomeLook.popoutWidth + 2 * Look.padding
            height: right.implicitHeight + 2 * Look.padding
            level: Look.barLevel
            radius: Look.radiusLarge

            Column {
                id: right
                x: Look.padding
                y: Look.padding
                width: HomeLook.popoutWidth
                spacing: Look.spacing

                HomeLightCard {
                    width: parent.width
                    entity: FakeHome.desk
                }
                HomeLightCard {
                    width: parent.width
                    entity: page.withProps(FakeHome.ceiling, {
                        state: "on",
                        dimmable: false,
                        name: "Hallway"
                    })
                }
                HomeLightCard {
                    width: parent.width
                    entity: FakeHome.ceiling
                }
                HomeLightCard {
                    width: parent.width
                    entity: page.withProps(FakeHome.ceiling, {
                        available: false,
                        state: "unavailable",
                        name: "Shelf"
                    })
                }
                HomeLightCard {
                    width: parent.width
                    entity: FakeHome.esp32
                    steady: true
                }
                HomeLightCard {
                    width: parent.width
                    entity: FakeHome.ent("light.stehlampe", "light", "Stehlampe", "off", {
                        power: 0
                    })
                    steady: true
                }
                HomeToggleRow {
                    width: parent.width
                    entity: FakeHome.ent("switch.tv_dongle", "switch", "TV Dongle", "on", {
                        power: 8
                    })
                }
                HomeSelect {
                    width: parent.width
                    entity: FakeHome.scene
                }
            }
        }
    }
}
