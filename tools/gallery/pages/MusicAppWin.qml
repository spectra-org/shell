import QtQuick
import "../shell/designs/minimal"
import "../shell/designs/minimal/music"

// A gallery frame for the music app: MusicApp in a plain window-
// coloured box (as the app window), its layout the fake one of
// `place` (FakeMusic.use's opts.layout).
//   place, app (read)
Rectangle {
    id: win

    property string place: "window"
    readonly property alias app: a

    width: 1400
    height: 900
    color: Look.surfaceColor("normal")

    MusicApp {
        id: a
        anchors.fill: parent
        place: win.place
        backdrop: win.color
    }
}
