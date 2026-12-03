import QtQuick
import "../shell/designs/minimal"
import "../shell/modules/stats"

// Game mode, close up (the docs site, 147): the HUD strip on the game's
// monitor, one half of the screen per [gaming.overlay] strip_edge (the
// strip where GameStrip puts it, over the game fullscreen: SceneGame), and
// the side panel's top cards (frame rate, GPU; no window and the crop
// ends between two cards, so nothing is cut). 16:9 (SceneCase crop).
//   (states) strip top, strip bottom, stats
Page {
    id: page

    readonly property var galleryStates: ({
            "strip top": FakeModes.gaming({
                overlay: "strip",
                strip_edge: "top"
            }),
            "strip bottom": FakeModes.gaming({
                overlay: "strip",
                strip_edge: "bottom"
            }),
            "stats": FakeModes.gaming({})
        })
    readonly property bool strip: Stats.place === "strip"
    readonly property bool atTop: Stats.stripEdge !== "bottom"

    SceneCase {
        label: Cells.variant
        crop: ({
                x: page.strip ? 480 : 1072,
                y: page.strip && !page.atTop ? 540 : 0,
                w: page.strip ? 960 : 848,
                h: page.strip ? 540 : 477
            })

        Loader {
            sourceComponent: page.strip ? stripScene : panelScene
        }
    }

    Component {
        id: stripScene

        SceneGame {
            id: game

            FakeGameStrip {
                anchors.horizontalCenter: parent.horizontalCenter
                y: page.atTop ? Look.space.sm : game.height - height - Look.space.sm
            }
        }
    }

    Component {
        id: panelScene

        SceneDesk {}
    }
}
