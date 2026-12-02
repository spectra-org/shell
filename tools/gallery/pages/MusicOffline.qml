import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// The library store: the server is unreachable, the stored copy
// browses (wide), with a quiet "Offline: stored library" chip.
Page {
    Component.onCompleted: FakeMusic.use({
        status: "offline",
        error: "network"
    })

    Column {
        spacing: Look.space.sm
        Label {
            role: "label"
            text: "Home · offline, from the stored library"
        }
        Surface {
            id: w
            width: 1400
            height: 820
            radius: Look.radiusLarge
            floating: true
            MusicApp {
                anchors.fill: parent
                backdrop: w.color
            }
        }
    }
}
