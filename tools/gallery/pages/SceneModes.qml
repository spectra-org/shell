import QtQuick
import "../shell/designs/minimal"

// The docs site's mode switch (147): the desk with no mode on (the one
// SceneSharing changes: Passwords open, the dock's calendar, weather and
// music as they are) and game mode on the same monitor (the game in a
// window, the side panel open, the dock slid out: SceneDesk from the
// state). Sharing and locked are SceneSharing and SceneLock.
//   (states) none, gaming
Page {
    readonly property var galleryStates: ({
            "none": {},
            "gaming": FakeModes.gaming({})
        })

    SceneCase {
        label: Cells.variant

        SceneDesk {
            id: desk

            readonly property bool game: Cells.variant === "gaming"

            SceneWindow {
                visible: !desk.game
                x: desk.areaX
                y: desk.areaY
                width: desk.areaW
                height: desk.areaH
                active: true

                PasswordsPage {
                    margin: 0
                    winW: desk.areaW
                    winH: desk.areaH
                    selected: "personal:gh"
                }
            }

            SceneWindow {
                visible: desk.game
                x: desk.areaX
                y: desk.areaY
                width: desk.areaW
                height: desk.areaH
                active: true

                SceneGame {}
            }
        }
    }
}
