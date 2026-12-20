import QtQuick
import "../shell/core"
import "../shell/modules/displays"
import "../shell/designs/minimal"
import "../shell/designs/minimal/displays"

// The display settings' layers (182) on a laptop with a projector: the
// Keep? dialog (CF1) as it shows on every monitor during a try, the
// Super+P picker (QP1) with Extend chosen, Identify's number.
Page {
    readonly property var galleryState: ({
            displays: FakeDisplays.laptop({
                trying: {
                    seq: 1,
                    seconds: 15
                }
            })
        })

    Column {
        spacing: Look.space.xxl

        Row {
            spacing: Look.space.xxl

            KeepCard {
                Component.onCompleted: Cells.add("keep", this)
            }
            IdentifyBadge {
                output: Displays.outputs[0] ?? null
                Component.onCompleted: Cells.add("identify", this)
            }
        }
        PickerCard {
            Component.onCompleted: Cells.add("picker", this)
        }
    }
}
