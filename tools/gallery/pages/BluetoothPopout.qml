import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/radios"
import "../nodes/bluetooth" as BluetoothNode

// The Bluetooth popout (166 BT1, 177 RA2) in every state of the mockup's
// board: paired and pair new, a code to confirm, a code to type, a paired
// device opened, connecting, a failed pairing, off, airplane mode, airplane with Bluetooth back on (177 RA2);
// then a legacy device's PIN (197).
Page {
    id: page

    // [label, bt, opened, net, airplane]
    readonly property var boards: [["Paired, pair new", "main", ""], ["Pair: confirm a code", "code", ""], ["Pair: type a code", "type", ""], ["A paired device opened", "main", "/org/bluez/hci0/dev_3"], ["Connecting", "connecting", ""], ["Pairing failed", "failed", ""], ["Bluetooth off", "off", ""], ["Airplane mode", "air", "", "air", true], ["Airplane, Bluetooth back on", "main", "", "air", true], ["Pair: enter a PIN", "pin", ""]]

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
                airplane: modelData[4] ?? false
                net: FakeRadios.net(modelData[3] ?? "connected")
                card: Component {
                    BluetoothNode.BluetoothPopout {
                        bt: f.bt
                        current: FakeRadios.pair(f.modelData[1])
                        airplane: f.airplane
                        airplaneAvailable: true
                        wifiOn: f.net.enabled
                        opened: f.modelData[2]
                    }
                }
            }
        }
    }
}
