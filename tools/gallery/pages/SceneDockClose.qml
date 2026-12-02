import QtQuick
import "../shell/designs/minimal"

// The widget dock on the hero desk, close up (the docs site, 147): the
// weather at its top right, the player at its bottom right, each at its
// default look, 16:9, grabbed 1920 px wide (SceneCase crop).
Page {
    id: page

    readonly property var cases: [
        {
            label: "weather",
            crop: {
                x: 960,
                y: 0,
                w: 960,
                h: 540
            }
        },
        {
            label: "media",
            crop: {
                x: 960,
                y: 540,
                w: 960,
                h: 540
            }
        }
    ]

    Grid {
        columns: 2
        spacing: Look.space.xl

        Repeater {
            model: page.cases

            SceneCase {
                required property var modelData
                label: modelData.label
                crop: modelData.crop

                SceneDesktop {}
            }
        }
    }
}
