import QtQuick
import "../shell/designs/minimal"

// The docs site's mode switch (147): the desk with no mode on (the one
// SceneSharing changes: Passwords open, the dock's calendar, weather and
// music as they are) and game mode on the same monitor (the game in a
// window, the side panel open, the dock slid out). Sharing and locked are
// SceneSharing and SceneLock.
//   (cells) none, gaming
Page {
    Row {
        spacing: Look.space.xl

        SceneCase {
            label: "none"

            SceneDesk {
                id: plain

                SceneWindow {
                    x: plain.areaX
                    y: plain.areaY
                    width: plain.areaW
                    height: plain.areaH
                    active: true

                    PasswordsPage {
                        margin: 0
                        winW: plain.areaW
                        winH: plain.areaH
                        selected: "personal:gh"
                    }
                }
            }
        }

        SceneCase {
            label: "gaming"

            SceneDesk {
                id: game

                modes: ["gaming"]
                dock: false
                panelWidth: Look.statsWidth

                SceneWindow {
                    x: game.areaX
                    y: game.areaY
                    width: game.areaW
                    height: game.areaH
                    active: true

                    SceneGame {}
                }

                overlay: SideDrawer {
                    x: game.width - width
                    width: implicitWidth
                    height: game.height
                    fullWidth: Look.statsWidth
                    Component.onCompleted: _progress = 1

                    FakeGamePanel {
                        anchors.fill: parent
                        color: "transparent"
                    }
                }
            }
        }
    }
}
