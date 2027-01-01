pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Spectra.Contracts
import Spectra.Design
import Spectra.Design.Minimal

// The Bluetooth popout the bluetooth node ships (166 BT1, 177 RA2); the
// bar's popout host loads it: the airplane block, the Bluetooth switch, its
// devices (BluetoothDevices: paired, pair new), a foot row into Settings ›
// Bluetooth. Discovery runs while it is open (`[bar.status] discover`).
// Pairing pins the popout, so a PIN field takes the keyboard.
//   bt:       bluetooth@1's state (default: live)
//   current:  pairing@1's `pairing` (default: live)
//   airplane, airplaneAvailable, wifiOn: shown instead of radios@1's
//             (gallery; wifiOn: Wi-Fi present and not blocked)
//   cfg:      the bar's [bar.status]
//   popouts:  the bar's BarPopoutState (null: the gallery)
//   opened:   a paired device's path opened; typed: a PIN typed (gallery)
ColumnLayout {
    id: root

    property var bt: bluetooth.state
    property var current: pairs.state.pairing ?? null
    property bool airplane: radios.state.airplane ?? false
    property bool airplaneAvailable: radios.state.rfkill ?? false
    property bool wifiOn: (radios.state.wifi?.present ?? false) && !(radios.state.wifi?.soft ?? false)
    property var cfg: null
    property var popouts: null
    property alias opened: devices.opened
    property alias typed: devices.typed

    readonly property real naturalWidth: Look.barPopoutMaxWidth - 2 * Look.padding

    spacing: Look.space.xs

    Bluetooth {
        id: bluetooth
    }
    Pairing {
        id: pairs
    }
    Radios {
        id: radios
    }

    Component.onCompleted: if (popouts !== null && (cfg?.discover ?? true))
        bluetooth.discover(true)
    Component.onDestruction: if (popouts !== null)
        bluetooth.discover(false)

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
        onToggled: bluetooth.setEnabled(!root.bt.enabled)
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
        current: root.current
        // The code needs room and the pointer may wander: keep it open.
        onPairStarted: if (root.popouts !== null)
            root.popouts.keep()
    }

    SettingsLink {
        Layout.fillWidth: true
        page: "bluetooth"
        text: "Bluetooth settings…"
        popouts: root.popouts
    }
}
