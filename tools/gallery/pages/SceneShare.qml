import QtQuick
import "../shell/designs/minimal"

// Sharing mode on a whole desktop, one scene per indicator look (the docs
// site, 147): the chip, the tab, the bar turning red, nothing (the frame
// alone); and the chip without the red frame.
Page {
    Grid {
        columns: 2
        spacing: Look.space.xl

        Repeater {
            model: [["chip", true], ["tab", true], ["bar", true], ["none", true], ["chip", false]]

            SceneCase {
                id: c
                required property var modelData
                label: modelData[0] + (modelData[1] ? "" : " no frame")

                SceneSharing {
                    shareLook: c.modelData[0]
                    frame: c.modelData[1]
                }
            }
        }
    }
}
