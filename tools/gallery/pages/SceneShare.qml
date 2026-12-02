import QtQuick
import "../shell/designs/minimal"

// Sharing mode on a whole desktop, one scene per indicator look (the docs
// site, 147): the chip, the tab, the bar turning red, nothing (the frame
// alone).
Page {
    Grid {
        columns: 2
        spacing: Look.space.xl

        Repeater {
            model: ["chip", "tab", "bar", "none"]

            SceneCase {
                id: c
                required property string modelData
                label: modelData

                SceneSharing {
                    shareLook: c.modelData
                }
            }
        }
    }
}
