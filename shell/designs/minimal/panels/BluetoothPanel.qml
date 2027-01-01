import QtQuick
import QtQuick.Layouts
import "../../../core"
import "../../../contracts" as Contracts
import ".."
import "../blocks"
import "../radios"

// Bluetooth as a page of a PanelFrame (178, Settings › Bluetooth), on the
// popout's contracts (bluetooth@1, pairing@1) and pieces: the airplane block, then its devices
// (BluetoothDevices: paired, pair new with the agent's code). BlueZ
// searches while `active`. The switch is the frame's header's; while
// Bluetooth is off the main button turns it on.
//   bt: bluetooth@1's state (default: live)
//   airplane, airplaneAvailable, wifiOn: shown instead of the live ones (gallery)
//   active: shown (searches); opened: a paired device opened (gallery)
//   hideNames: device names hidden (Settings while sharing)
//   hasMain, mainText, mainIcon, mainEnabled, main()
ColumnLayout {
    id: root

    property var bt: bluetooth.state
    property bool airplane: radios.state.airplane ?? false
    property bool airplaneAvailable: radios.state.rfkill ?? false
    property bool wifiOn: network.state.enabled
    property bool active: true
    property alias opened: devices.opened
    property bool hideNames: false

    readonly property bool hasMain: !bt.enabled
    readonly property string mainText: "Turn on Bluetooth"
    readonly property string mainIcon: "bluetooth"
    readonly property bool mainEnabled: bt.present
    function main(): void {
        bluetooth.setEnabled(true);
    }

    spacing: Look.space.sm

    Contracts.Network {
        id: network
    }
    Contracts.Radios {
        id: radios
    }
    Contracts.Bluetooth {
        id: bluetooth
    }

    // Only what this page turned on is turned off again.
    property bool searching: false
    function search(on: bool): void {
        if (on !== searching) {
            searching = on;
            bluetooth.discover(on);
        }
    }
    onActiveChanged: search(active && bt.enabled)
    readonly property bool on: bt.enabled
    onOnChanged: search(active && on)
    Component.onCompleted: search(active && bt.enabled)
    Component.onDestruction: search(false)

    AirplaneRow {
        Layout.fillWidth: true
        available: root.airplaneAvailable
        on: root.airplane
        wifiOn: root.wifiOn
        btOn: root.bt.enabled
    }
    EmptyNote {
        visible: !root.bt.enabled
        Layout.fillWidth: true
        icon: "bluetooth_disabled"
        iconColor: Theme.outline
        text: !root.bt.present ? "No Bluetooth adapter" : root.airplane ? "Off by airplane mode. Turn it on here for a headset on the plane; airplane mode stays on." : "Bluetooth is off"
    }
    BluetoothDevices {
        id: devices
        visible: root.bt.enabled
        Layout.fillWidth: true
        bt: root.bt
        hideNames: root.hideNames
    }
}
