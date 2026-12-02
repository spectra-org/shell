import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// The music library while the player (mpv) is not running: the
// library still browses, now playing and the strip say why, nothing plays.
Page {
    Component.onCompleted: FakeMusic.use({
        player_error: "not_found"
    })

    Row {
        spacing: Look.space.xl

        Column {
            spacing: Look.space.sm
            Label {
                role: "label"
                text: "player not_found · narrow"
            }
            Surface {
                id: n
                width: MusicLook.drawer.w
                height: 640
                radius: Look.radiusLarge
                level: Look.barLevel
                floating: true
                MusicApp {
                    anchors.fill: parent
                    backdrop: n.color
                }
            }
        }
        Column {
            spacing: Look.space.sm
            Label {
                role: "label"
                text: "player not_found · wide"
            }
            Surface {
                id: w
                width: 1000
                height: 640
                radius: Look.radiusLarge
                floating: true
                MusicApp {
                    anchors.fill: parent
                    backdrop: w.color
                }
            }
        }
    }
}
