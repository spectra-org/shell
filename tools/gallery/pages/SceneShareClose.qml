import QtQuick
import "../shell/designs/minimal"

// Close-ups of the workspaces while one is shared (the docs site, 147): one
// per [sharing.indicator] workspace_mark on workspace 1 (the shared
// browser; the active one's own fill would hide the tint), the top of the bar
// with the desktop beside it, 16:9, grabbed 1280 px wide (SceneCase crop).
Page {
    Grid {
        columns: 2
        spacing: Look.space.xl

        Repeater {
            model: ["encase", "tint", "dot", "none"]

            SceneCase {
                id: c
                required property string modelData
                label: "mark " + modelData
                crop: ({
                        x: 0,
                        y: 0,
                        w: 640,
                        h: 360
                    })

                SceneSharing {
                    workspaceMarks: ({
                            ids: c.modelData === "none" ? [] : [1],
                            specials: []
                        })
                    workspaceMark: c.modelData
                }
            }
        }
    }
}
