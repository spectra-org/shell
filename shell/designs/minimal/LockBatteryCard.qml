pragma ComponentBehavior: Bound

import QtQuick
import "../../modules/lock"
import "../../modules/connect"
import "battery"

// The lock's "battery" entry in its `[lock.battery] look` (176):
// "devices" a Devices card with a row per device (LD3, default), "power"
// a Power card with a ring per device (LD1). LockView hides it when there
// is nothing to show.
//   privacy: "full" | "glance"
//   devices: the batteries (LockBatteries; default: from UPower)
//   connect: ConnectInfo (default: live)
//   look:    "devices" | "power" (default: the config's)
//   now:     the time "2 h ago" counts from (default: the clock)
Loader {
    id: root

    property string privacy: "full"
    property var devices: Lock.upower ? batteries.fromUPower() : []
    property var connect: Connect.info
    property string look: Lock.batteryLook
    property real now: clock.now
    property bool empty: false
    readonly property var shown: batteries.shown

    readonly property LockBatteries model: LockBatteries {
        id: batteries
        devices: root.devices
        privacy: root.privacy
        connect: root.connect
    }

    readonly property QtObject clock: QtObject {
        id: clock
        property real now: Date.now()
        readonly property Timer tick: Timer {
            interval: 60000
            running: true
            repeat: true
            onTriggered: clock.now = Date.now()
        }
    }

    sourceComponent: look === "power" ? powerCard : devicesCard

    Component {
        id: devicesCard
        BatteryDevicesCard {
            model: root.model
            now: root.now
        }
    }
    Component {
        id: powerCard
        BatteryPowerCard {
            model: root.model
        }
    }
}
