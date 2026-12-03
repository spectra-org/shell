import QtQuick
import "../shell/designs/minimal"

// Sharing mode on a whole desktop, one state per indicator look (the docs
// site, 147): the chip, the tab, the bar turning red, nothing (the frame
// alone); and the chip without the red frame.
//   (states) chip, tab, bar, none, chip no frame
Page {
    readonly property var galleryStates: ({
            "chip": FakeModes.sharing({
                look: "chip"
            }, {}),
            "tab": FakeModes.sharing({
                look: "tab"
            }, {}),
            "bar": FakeModes.sharing({
                look: "bar"
            }, {}),
            "none": FakeModes.sharing({
                look: "none"
            }, {}),
            "chip no frame": FakeModes.sharing({
                look: "chip",
                frame: false
            }, {})
        })

    SceneCase {
        label: Cells.variant

        SceneSharing {}
    }
}
