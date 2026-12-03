import QtQuick
import "../shell/modules/home"

// A close-up of the bar's home entry (`[bar] look`) on the hero desk, the
// bottom of the bar. The entry reads the home's state from a singleton
// (Home.fake), so each value is a page of its own: SceneHomeChipClose,
// SceneHomeGlyphClose. Gallery only.
//   look: "chip" | "glyph"
Page {
    id: page

    property string look: "chip"

    Component.onCompleted: Home.fake = FakeHome.info(true, {
        look: page.look
    })
    Component.onDestruction: Home.fake = null

    SceneCase {
        label: page.look
        crop: ({
                x: 0,
                y: 855,
                w: 400,
                h: 225
            })

        SceneDesk {
            bar: ({
                    entries: ["workspaces", "spacer", "home", "clock", "audio", "modes"]
                })
        }
    }
}
