import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/radios"

// The Bluetooth popout (166 BT1, AP1) in every state of the mockup's
// board: paired and pair new, a code to confirm, a code to type, a paired
// device opened, connecting, a failed pairing, off, airplane mode.
Page {
    id: page

    readonly property var boards: [["Paired, pair new", "main", ""], ["Pair: confirm a code", "code", ""], ["Pair: type a code", "type", ""], ["A paired device opened", "main", "/org/bluez/hci0/dev_3"], ["Connecting", "connecting", ""], ["Pairing failed", "failed", ""], ["Bluetooth off", "off", ""], ["Airplane mode", "air", ""]]

    Grid {
        columns: 4
        spacing: Look.space.xl

        Repeater {
            model: page.boards

            RadioFrame {
                id: f
                required property var modelData
                label: modelData[0]
                bt: FakeRadios.bt(modelData[1])
                airplane: modelData[1] === "air"
                net: modelData[1] === "air" ? FakeRadios.net("air") : FakeRadios.net("connected")
                card: Component {
                    BluetoothCard {
                        bt: f.bt
                        airplane: f.airplane
                        airplaneAvailable: true
                        opened: f.modelData[2]
                    }
                }
            }
        }
    }
}
