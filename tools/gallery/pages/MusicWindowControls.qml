import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// The music app window on a desktop with title bars (179 WC1, mockup
// FilesWindowControls): no desktop title bar, the window's own minimize,
// maximize and close at the header's end (`galleryWindow`: what AppWindow
// says of its frame). MusicWindowMax: maximized, the restore icon.
Page {
    id: page

    property bool max: false
    readonly property var galleryWindow: ({
            ownControls: true,
            frameless: true,
            maximized: page.max
        })

    Component.onCompleted: FakeMusic.use({})

    Rectangle {
        id: win
        width: 1536
        height: 400
        color: Look.surfaceColor("normal")
        clip: true
        MusicApp {
            width: parent.width
            height: 864
            backdrop: win.color
            router.stack: [
                {
                    view: "home"
                }
            ]
        }
    }
}
