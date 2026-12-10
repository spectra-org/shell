import QtQuick
import "../shell/core"
import "../shell/modules/layouts"
import "../shell/designs/minimal"
import "../shell/designs/minimal/layouts"
import "../shell/designs/minimal/blocks"

// The dock pill (166 DK2): a remembered layout restored on replug, at the
// top of the main monitor over a bar and a window (the pill as it rests
// during its 3 s; the module shows it only on a live restore).
Page {
    readonly property var galleryState: ({
            layouts: {
                enable: true,
                saved: [],
                restored: "DELL U2723QE",
                restored_seq: 1
            }
        })

    Rectangle {
        width: 820
        height: 200
        color: Theme.surfaceContainerLowest
        clip: true

        Surface {
            width: Look.barWidth
            height: parent.height
            level: Look.barLevel
        }
        Surface {
            x: Look.barWidth + Look.space.lg
            y: 80
            width: 560
            height: parent.height
            level: "high"
            radius: Look.radiusNormal
        }
        LayoutPill {
            x: Look.barWidth + (parent.width - Look.barWidth - width) / 2
            shown: true
            name: Layouts.restored
        }
    }
}
