import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/radios"
import "../nodes/network" as NetworkNode

// The Wi-Fi popout (166 NW3, 177 RA2) in every state of the mockup's board:
// connected, scanning, a password, connecting, a wrong password, a saved
// network opened, limited (portal), wired, not connected, off; then RA2's
// three (177): Bluetooth off, airplane mode, airplane with Wi-Fi back on.
Page {
    id: page

    // [label, net, opened, wrong password, bt, airplane]
    readonly property var boards: [["Connected", "connected", "", false], ["Scanning", "scan", "", false], ["A secured network", "connected", "Neighbour-5G", false], ["Connecting", "connecting", "", false], ["Wrong password", "wrong", "Neighbour-5G", true], ["A saved network", "connected", "Office-WLAN", false], ["Limited (portal)", "limited", "", false], ["Ethernet", "eth", "", false], ["On, not connected", "none", "", false], ["Wi-Fi off", "off", "", false], ["Bluetooth off", "connected", "", false, "off"], ["Airplane mode", "air", "", false, "air", true], ["Airplane, Wi-Fi back on", "connected", "", false, "air", true]]

    Grid {
        columns: 4
        spacing: Look.space.xl

        Repeater {
            model: page.boards

            RadioFrame {
                id: f
                required property var modelData
                label: modelData[0]
                net: FakeRadios.net(modelData[1])
                bt: FakeRadios.bt(modelData[4] ?? "main")
                airplane: modelData[5] ?? false
                card: Component {
                    NetworkNode.NetworkPopout {
                        net: f.net
                        airplane: f.airplane
                        airplaneAvailable: true
                        btOn: f.bt.enabled
                        opened: f.modelData[2]
                        typed: f.modelData[2] === "" ? "" : f.modelData[3] ? "sunflower42" : "sunflower42!"
                        reveal: f.modelData[3]
                    }
                }
            }
        }
    }
}
