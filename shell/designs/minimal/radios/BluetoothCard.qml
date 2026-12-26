pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import ".."
import "../../../core"
import "../../../modules/bluetooth"
import "../../../contracts" as Contracts
import "../../../modules/radios"
import "../blocks"

// The Bluetooth popout (166 BT1, 177 RA2), inside BarPopout: the airplane block,
// the Bluetooth switch, its devices (BluetoothDevices: paired, pair new),
// a foot row into Settings › Bluetooth.
// Discovery runs while it is open (`[bar.status] discover`).
//   bt:       the Bluetooth state (default: live, Bt.view)
//   airplane, airplaneAvailable, wifiOn: shown instead of the live ones (gallery)
//   cfg:      the bar's [bar.status]
//   popouts:  the bar's BarPopoutState (null: the gallery)
//   opened:   a paired device's path opened (gallery)
ColumnLayout {
    id: root

    property var bt: Bt.view
    property bool airplane: Radios.airplane
    property bool airplaneAvailable: Radios.available
    property bool wifiOn: network.state.enabled
    property var cfg: null
    property var popouts: null
    property alias opened: devices.opened

    readonly property real naturalWidth: Look.barPopoutMaxWidth - 2 * Look.padding

    spacing: Look.space.xs

    Contracts.Network {
        id: network
    }

    Component.onCompleted: if (popouts !== null && (cfg?.discover ?? true))
        Bt.discover(true)
    Component.onDestruction: if (popouts !== null)
        Bt.discover(false)

    AirplaneRow {
        Layout.fillWidth: true
        available: root.airplaneAvailable
        on: root.airplane
        wifiOn: root.wifiOn
        btOn: root.bt.enabled
    }

    RadioHeader {
        Layout.fillWidth: true
        title: "Bluetooth"
        checked: root.bt.enabled
        onToggled: Bt.setEnabled(!root.bt.enabled)
    }

    EmptyNote {
        visible: !root.bt.enabled
        Layout.fillWidth: true
        icon: "bluetooth_disabled"
        text: root.airplane ? "Off by airplane mode. Turn it on here for a headset on the plane; airplane mode stays on." : "Bluetooth is off"
    }

    BluetoothDevices {
        id: devices
        visible: root.bt.enabled
        Layout.fillWidth: true
        bt: root.bt
        // The code needs room and the pointer may wander: keep it open.
        onPairStarted: if (root.popouts !== null)
            root.popouts.pin("bluetooth", "bluetooth", null, root.popouts.anchorY)
    }

    SettingsLink {
        Layout.fillWidth: true
        page: "bluetooth"
        text: "Bluetooth settings…"
        popouts: root.popouts
    }
}
