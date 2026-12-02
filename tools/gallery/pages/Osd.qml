import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"

// The OSD: the four looks, each as a column and as a row, with
// volume, mic and brightness, and with volume and mic muted. Each look on a
// backdrop like the mockup's (surfaceContainerHigh to surface), so discs,
// cards and shadows show.
Page {
    id: page

    readonly property var looks: ["discs", "card", "bare", "sliders"]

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
                            volume: 0.54
                            muted: false
                            micVolume: 0.8
                            micMuted: false
                            brightness: 70
                        }
                        OsdPanelContent {
                            look: c.modelData
                            vertical: true
                            rows: ["volume", "mic"]
                            volume: 0.3
                            muted: true
                            micVolume: 0.5
                            micMuted: true
                        }
                    }

                    OsdPanelContent {
                        look: c.modelData
                        vertical: false
                        rows: ["volume", "mic", "brightness"]
                        volume: 0.54
                        muted: false
                        micVolume: 0.8
                        micMuted: false
                        brightness: 70
                    }
                    OsdPanelContent {
                        look: c.modelData
                        vertical: false
                        rows: ["volume", "mic"]
                        volume: 0.3
                        muted: true
                        micVolume: 0.5
                        micMuted: true
                    }
                }
            }
        }
    }
}
