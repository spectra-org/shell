import QtQuick
import "../shell/designs/minimal"

// Game mode's side panel in whole scenes (the docs site, 147): the monitor
// beside the game, the music app floating there, the panel on the right
// edge with the widget dock slid out ([gaming] dock "replace") or moved
// beside it ("stack"), as SceneDesk does from the state. SceneGameClose
// crops the same desk.
//   (states) panel replace, panel stack
Page {
    readonly property var galleryStates: ({
            "panel replace": FakeModes.gaming({
                dock: "replace"
            }),
            "panel stack": FakeModes.gaming({
                dock: "stack"
            })
        })

    SceneCase {
        label: Cells.variant

        SceneGamePanel {}
    }
}
