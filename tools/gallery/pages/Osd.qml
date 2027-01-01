import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "fakeLevels.js" as Fake

// The OSD: the four looks, each as a column and as a row, with
// volume, mic and brightness, and with volume and mic muted. Each look on a
// backdrop like the mockup's (surfaceContainerHigh to surface), so discs,
// cards and shadows show.
Page {
    id: page

    readonly property var looks: ["discs", "card", "bare", "sliders"]
    readonly property var normal: Fake.state(Fake.audio(0.54, false, 0.8, false), [Fake.screen("DP-1", 70)])
    readonly property var muted: Fake.state(Fake.audio(0.3, true, 0.5, true))

    Row {
        spacing: Look.space.xl

        Repeater {
            model: page.looks

            Rectangle {
                id: c
                required property string modelData
                width: col.width + 2 * Look.space.xl
                height: col.height + 2 * Look.space.xl
                radius: 14
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop {
                        position: 0
                        color: Theme.surfaceContainerHigh
                    }
                    GradientStop {
                        position: 0.6
                        color: Theme.surface
                    }
                    GradientStop {
                        position: 1
                        color: Qt.darker(Theme.tertiaryContainer, 1.3)
                    }
                }

                Column {
                    id: col
                    x: Look.space.xl
                    y: Look.space.xl
                    spacing: Look.space.lg

                    Label {
                        role: "label"
                        text: c.modelData
                    }

                    Row {
                        spacing: Look.space.xl

                        OsdPanelContent {
                            look: c.modelData
                            vertical: true
                            rows: ["volume", "mic", "brightness"]
                            levels: page.normal
                            monitor: "DP-1"
                        }
                        OsdPanelContent {
                            look: c.modelData
                            vertical: true
                            rows: ["volume", "mic"]
                            levels: page.muted
                        }
                    }

                    OsdPanelContent {
                        look: c.modelData
                        vertical: false
                        rows: ["volume", "mic", "brightness"]
                        levels: page.normal
                        monitor: "DP-1"
                    }
                    OsdPanelContent {
                        look: c.modelData
                        vertical: false
                        rows: ["volume", "mic"]
                        levels: page.muted
                    }
                }
            }
        }
    }
}
