import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/game"

// The game overlay as a HUD strip over a fake game: with FPS
// and the replay buffer on, and without MangoHud.
Page {
    Column {
        spacing: Look.space.xl

        Repeater {
            model: [
                {
                    fps: {
                        fps: 144,
                        frametime_ms: 6.9,
                        low1: 118,
                        max_ms: 21,
                        graph: []
                    },
                    clips: {
                        active: true
                    }
                },
                {
                    fps: null,
                    clips: {
                        active: false
                    }
                }
            ]

            Rectangle {
                id: game
                required property var modelData
                width: 900
                height: 120
                radius: Look.radiusSmall
                gradient: Gradient {
                    GradientStop {
                        position: 0
                        color: Theme.tertiaryContainer
                    }
                    GradientStop {
                        position: 1
                        color: Theme.surfaceContainerLowest
                    }
                }

                GameStripContent {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: Look.space.sm
                    fps: game.modelData.fps
                    gpuDetail: ({
                            temp_c: 71
                        })
                    session: ({
                            class: "x",
                            pid: 1,
                            started: 1000,
                            away_since: null
                        })
                    nowMs: (1000 + 6130) * 1000
                    clips: game.modelData.clips
                }
            }
        }
    }
}
