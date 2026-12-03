import QtQuick
import "../shell/designs/minimal"

// Game mode's side panel in whole scenes (the docs site, 147): the monitor
// beside the game, the music app floating there, the panel on the right
// edge (as StatsPanel: the drawer open) with the widget dock slid out
// ("replace") or moved beside it ("stack"). Fake stats: FakeGamePanel.
// SceneGameClose crops the same desk.
//   (cells) panel replace, panel stack
Page {
    Row {
        spacing: Look.space.xl

        Repeater {
            model: ["replace", "stack"]

            SceneCase {
                required property string modelData
                label: "panel " + modelData

                SceneGamePanel {
                    dockStays: modelData === "stack"
                }
            }
        }
    }
}
