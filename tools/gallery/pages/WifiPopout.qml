import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/radios"

// The Wi-Fi popout (166 NW3, AP1) in every state of the mockup's board:
// connected, scanning, a password, connecting, a wrong password, a saved
// network opened, limited (portal), wired, not connected, off, airplane.
Page {
    id: page

    readonly property var boards: [["Connected", "connected", "", false], ["Scanning", "scan", "", false], ["A secured network", "connected", "Neighbour-5G", false], ["Connecting", "connecting", "", false], ["Wrong password", "wrong", "Neighbour-5G", true], ["A saved network", "connected", "Office-WLAN", false], ["Limited (portal)", "limited", "", false], ["Ethernet", "eth", "", false], ["On, not connected", "none", "", false], ["Wi-Fi off", "off", "", false], ["Airplane mode", "air", "", false]]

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
                airplane: modelData[1] === "air"
                card: Component {
                    WifiCard {
                        net: f.net
                        airplane: f.airplane
                        airplaneAvailable: true
                        opened: f.modelData[2]
                        typed: f.modelData[2] === "" ? "" : f.modelData[3] ? "sunflower42" : "sunflower42!"
                        reveal: f.modelData[3]
                    }
                }
            }
        }
    }
}
