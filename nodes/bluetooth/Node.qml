import Quickshell
import Quickshell.Bluetooth
import QtQuick
import Spectra.Contracts
import "item.js" as Item

// bluetooth@1 from BlueZ through Quickshell.Bluetooth (166 BT1), plus the
// bar's Bluetooth item. Pairing is pairing@1's (the daemon's agent: qs has
// no agent API).
BluetoothProvider {
    id: root

    node: "bluetooth"

    // rfkill's Bluetooth block and airplane mode, from radios@1.
    readonly property Radios radios: Radios {
        node: "bluetooth"
    }
    readonly property bool blocked: root.radios.state?.bluetooth?.soft ?? false

    readonly property var adapter: Bluetooth.defaultAdapter
    // A ThinkPad's rfkill powers the USB chip off, so the adapter leaves
    // BlueZ while blocked: rfkill still knowing the radio keeps it present.
    readonly property bool present: adapter !== null || (root.radios.state?.bluetooth?.present ?? false)

    readonly property IndicatorProvider indicator: IndicatorProvider {
        node: "bluetooth"
        state: ({
                items: Item.items(root.state, root.radios.state?.airplane ?? root.blocked)
            })
    }

    function entry(d: var): var {
        return {
            path: d.dbusPath,
            name: d.name !== "" ? d.name : d.deviceName,
            icon: d.icon,
            connected: d.connected,
            connecting: d.state === BluetoothDeviceState.Connecting,
            battery: d.batteryAvailable ? Math.round(d.battery * 100) : -1,
            named: d.name !== "" && d.name.replace(/[-:]/g, "") !== d.address.replace(/:/g, "")
        };
    }

    readonly property var devices: root.adapter?.devices?.values ?? []

    state: {
        const paired = root.devices.filter(d => d.paired).map(root.entry);
        paired.sort((a, b) => (b.connected ? 1 : 0) - (a.connected ? 1 : 0));
        const found = root.devices.filter(d => !d.paired).map(root.entry);
        found.sort((a, b) => (b.named ? 1 : 0) - (a.named ? 1 : 0));
        return {
            present: root.present,
            enabled: (root.adapter?.enabled ?? false) && !root.blocked,
            discovering: root.adapter?.discovering ?? false,
            paired: paired,
            found: found
        };
    }

    // Powered fails while rfkill blocks: on lifts the block first, then
    // retries until BlueZ takes it (the adapter may come back meanwhile).
    property bool wantOn: false
    onSetEnabledRequested: (on, reply) => {
        if (!root.adapter && !(on && root.blocked))
            return root.fail(reply, "no Bluetooth adapter");
        if (on && root.blocked) {
            root.wantOn = true;
            root.radios.block("bluetooth", false);
            retry.restart();
            return;
        }
        root.wantOn = false;
        root.adapter.enabled = on;
    }

    readonly property Timer retry: Timer {
        interval: 400
        repeat: true
        property int left: 10
        onRunningChanged: if (running)
            left = 10
        onTriggered: {
            if (!root.wantOn || --left <= 0) {
                stop();
                return;
            }
            if (!root.blocked && root.adapter) {
                root.adapter.enabled = true;
                root.wantOn = false;
                stop();
            }
        }
    }

    // BlueZ stops a search when qs's connection goes too.
    onDiscoverRequested: (on, reply) => {
        const a = root.need(root.adapter, reply, "no Bluetooth adapter");
        if (a?.enabled && a.discovering !== on)
            a.discovering = on;
    }

    function device(path: string, reply: int): var {
        return root.need(root.devices.find(d => d.dbusPath === path), reply, "no device " + path);
    }
    onConnectRequested: (device, reply) => root.device(device, reply)?.connect()
    onDisconnectRequested: (device, reply) => root.device(device, reply)?.disconnect()
    onForgetRequested: (device, reply) => root.device(device, reply)?.forget()
}
