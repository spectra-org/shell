import QtQuick
import "../shell/designs/minimal"

// Game mode, close up (the docs site, 147): the HUD strip on the game's
// monitor, one half of the screen per `strip_edge` (the strip where
// GameStrip puts it, over the game fullscreen: SceneGame), and the side
// panel's stats (CPU, GPU, RAM, frame rate: the top of SceneGamePanel's
// right edge). 16:9, grabbed 1920 px wide (SceneCase crop).
Page {
    id: page

    readonly property var topHalf: ({
            x: 480,
            y: 0,
            w: 960,
            h: 540
        })
    readonly property var bottomHalf: ({
            x: 480,
            y: 540,
            w: 960,
            h: 540
        })

    Grid {
        columns: 3
        spacing: Look.space.xl

        Repeater {
            model: ["top", "bottom"]

            SceneCase {
                id: c
                required property string modelData
                label: "strip " + modelData
                crop: modelData === "top" ? page.topHalf : page.bottomHalf

                SceneGame {
                    id: game

                    FakeGameStrip {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: c.modelData === "top" ? Look.space.sm : game.height - height - Look.space.sm
                    }
                }
            }
        }

        SceneCase {
            label: "stats"
            crop: ({
                    x: 960,
                    y: 0,
                    w: 960,
                    h: 540
                })

            SceneGamePanel {}
        }
    }
}
