import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/radios"

// The bar's status pill (166 NW3, 177 RA2: an off radio stays, dimmed) in every state of the mockup's bar
// board, then the lone `wifi` and `bluetooth` entries and a desktop with
// neither radio nor battery (nothing drawn).
Page {
    id: page

    readonly property var states: [
        {
            label: "Connected, strong\nBT: headphones",
            net: FakeRadios.net("connected"),
            bt: FakeRadios.bt("main")
        },
        {
            label: "Connected, weak\nBT on, idle",
            net: FakeRadios.net("weak"),
            bt: FakeRadios.bt("idle")
        },
        {
            label: "Connecting",
            net: FakeRadios.net("connecting"),
            bt: FakeRadios.bt("main")
        },
        {
            label: "Limited (portal)\nBT off",
            net: FakeRadios.net("limited"),
            bt: FakeRadios.bt("off")
        },
        {
            label: "On, not connected",
            net: FakeRadios.net("none"),
            bt: FakeRadios.bt("idle")
        },
        {
            label: "Airplane mode",
            net: FakeRadios.net("air"),
            bt: FakeRadios.bt("air"),
            airplane: true
        },
        {
            label: "Ethernet",
            net: FakeRadios.net("eth"),
            bt: FakeRadios.bt("main")
        },
        {
            label: "Airplane, Wi-Fi\nback on",
            net: FakeRadios.net("connected"),
            bt: FakeRadios.bt("air"),
            airplane: true
        },
        {
            label: "Airplane, BT\nback on",
            net: FakeRadios.net("air"),
            bt: FakeRadios.bt("main"),
            airplane: true
        },
        {
            label: "BT off by\nits switch",
            net: FakeRadios.net("connected"),
            bt: FakeRadios.bt("off")
        }
    ]

    Column {
        spacing: Look.space.xl

        Row {
            spacing: Look.space.lg

            Repeater {
                model: page.states

                Column {
                    id: s
                    required property var modelData
                    spacing: Look.space.sm

                    Surface {
                        width: Look.barWidth
                        height: 160
                        level: Look.barLevel
                        radius: Look.barFloating ? Look.radiusFull : Look.radiusSmall

                        Case {
                            states: ({
                                    "indicator@1": Object.assign(FakeIndicators.radios(s.modelData.net, s.modelData.airplane ?? false, s.modelData.bt), FakeIndicators.battery(FakeRadios.power))
                                })
                            StatusEntry {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: Look.space.lg
                            }
                        }
                    }
                    Label {
                        width: 96
                        role: "caption"
                        wrapMode: Text.Wrap
                        text: s.modelData.label
                    }
                }
            }
        }

        Row {
            spacing: Look.space.lg

            Repeater {
                model: [
                    {
                        label: "wifi entry",
                        icons: ["wifi"]
                    },
                    {
                        label: "bluetooth entry",
                        icons: ["bluetooth"]
                    },
                    {
                        label: "desktop: nothing",
                        icons: ["wifi", "bluetooth", "battery"],
                        desktop: true
                    }
                ]

                Column {
                    id: e
                    required property var modelData
                    spacing: Look.space.sm

                    Surface {
                        width: Look.barWidth
                        height: 80
                        level: Look.barLevel
                        radius: Look.barFloating ? Look.radiusFull : Look.radiusSmall

                        Case {
                            states: ({
                                    "indicator@1": Object.assign(FakeIndicators.radios(e.modelData.desktop ? Object.assign(FakeRadios.net("none"), {
                                        present: false
                                    }) : FakeRadios.net("connected"), false, e.modelData.desktop ? Object.assign(FakeRadios.bt("main"), {
                                        present: false
                                    }) : FakeRadios.bt("main")), FakeIndicators.battery(e.modelData.desktop ? FakeRadios.noBattery : FakeRadios.power))
                                })
                            StatusEntry {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: Look.space.lg
                                icons: e.modelData.icons
                                pill: !!e.modelData.desktop
                            }
                        }
                    }
                    Label {
                        role: "caption"
                        text: e.modelData.label
                    }
                }
            }
        }
    }
}
