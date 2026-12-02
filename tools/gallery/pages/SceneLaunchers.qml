import QtQuick
import "../shell/designs/minimal"

// The launcher's look and place as whole desktops (the docs site, 147): one
// scene per value, the other setting at its default.
Page {
    Grid {
        columns: 2
        spacing: Look.space.xl

        Repeater {
            model: [["tint", "bottom"], ["filled", "bottom"], ["tint", "top"], ["tint", "center"], ["tint", "bar"], ["tint", "corner"]]

            SceneCase {
                id: c
                required property var modelData
                label: modelData[0] + " " + modelData[1]

                SceneLauncher {
                    look: c.modelData[0]
                    position: c.modelData[1]
                }
            }
        }
    }
}
