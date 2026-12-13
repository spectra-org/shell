pragma Singleton

import Quickshell
import Quickshell.Bluetooth
import QtQuick
import "../../core"

// Bluetooth from BlueZ through Quickshell.Bluetooth (166 BT1); pairing
// through the daemon's agent (state.radios.pairing). Data only. `view` is
// a plain object a design draws (the gallery passes its own); the
// functions act on the live devices by their BlueZ path.
//   view: {present, enabled, discovering,
//          paired ([{path, name, icon, connected, connecting, battery
//                    (0-100, -1 unknown)}], connected first),
//          found ([{path, name, icon, named}], named first),
//          pairing ({path, name, icon, step, passkey, error} or null)}
Singleton {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    // A ThinkPad's rfkill powers the USB chip off, so the adapter leaves
    // BlueZ while blocked: rfkill still knowing the radio keeps it present.
    readonly property bool present: adapter !== null || (Daemon.state?.radios?.bluetooth?.present ?? false)
    // rfkill's block and the pairing, from the daemon (state.radios).
    readonly property bool blocked: Daemon.state?.radios?.bluetooth?.soft ?? false
    readonly property var pairing: Daemon.state?.radios?.pairing ?? null
    readonly property bool enabled: (adapter?.enabled ?? false) && !root.blocked
    // Wants on while rfkill lets go (Powered fails while blocked).
    property bool _wantOn: false

    // The gallery's fake Bluetooth (the shape of `view`); null: the live one.
    property var fake: null
    readonly property var view: fake ?? live
    readonly property var live: {
        const ds = root.adapter?.devices?.values ?? [];
        const dev = d => ({
                    path: d.dbusPath,
                    name: d.name !== "" ? d.name : d.deviceName,
                    icon: d.icon,
                    connected: d.connected,
                    connecting: d.state === BluetoothDeviceState.Connecting,
                    battery: d.batteryAvailable ? Math.round(d.battery * 100) : -1,
                    named: d.name !== "" && d.name.replace(/[-:]/g, "") !== d.address.replace(/:/g, "")
                });
        const paired = ds.filter(d => d.paired).map(dev);
        paired.sort((a, b) => (b.connected ? 1 : 0) - (a.connected ? 1 : 0));
        const found = ds.filter(d => !d.paired).map(dev);
        found.sort((a, b) => (b.named ? 1 : 0) - (a.named ? 1 : 0));
        const p = root.pairing;
        const pd = p ? ds.find(d => d.dbusPath === p.device) : null;
        return {
            present: root.present,
            enabled: root.enabled,
            discovering: root.adapter?.discovering ?? false,
            paired: paired,
            found: found,
            pairing: p ? Object.assign({
                path: p.device,
                name: pd ? dev(pd).name : "",
                icon: pd?.icon ?? ""
            }, p) : null
        };
    }

    function byPath(path: string): var {
        return (adapter?.devices?.values ?? []).find(d => d.dbusPath === path) ?? null;
    }

    // On: also lifts rfkill's block; BlueZ takes Powered once it is lifted.
    function setEnabled(on: bool): void {
        if (!adapter && !(on && root.blocked))
            return;
        if (on && root.blocked) {
            _wantOn = true;
            Daemon.send({
                type: "radio_block",
                radio: "bluetooth",
                blocked: false
            });
            retry.restart();
            return;
        }
        _wantOn = false;
        if (adapter)
            adapter.enabled = on;
    }

    Timer {
        id: retry
        interval: 400
        repeat: true
        property int left: 10
        onRunningChanged: if (running)
            left = 10
        onTriggered: {
            if (!root._wantOn || --left <= 0) {
                stop();
                return;
            }
            if (!root.blocked && root.adapter) {
                root.adapter.enabled = true;
                root._wantOn = false;
                stop();
            }
        }
    }

    // Discovery while the popout is open (BlueZ stops it when qs goes too).
    function discover(on: bool): void {
        if (adapter && adapter.enabled && adapter.discovering !== on)
            adapter.discovering = on;
    }

    function connect(path: string): void {
        byPath(path)?.connect();
    }
    function disconnect(path: string): void {
        byPath(path)?.disconnect();
    }
    function forget(path: string): void {
        byPath(path)?.forget();
    }

    // Through the daemon: its agent answers BlueZ's questions.
    function pair(path: string): void {
        Daemon.send({
            type: "bluetooth_pair",
            device: path
        });
    }
    function answer(accept: bool): void {
        Daemon.send({
            type: "bluetooth_pair_reply",
            accept: accept
        });
    }

    // A Material Symbols glyph for BlueZ's icon name.
    function glyph(icon: string): string {
        if (icon.indexOf("headphone") >= 0 || icon.indexOf("headset") >= 0)
            return "headphones";
        if (icon.indexOf("mouse") >= 0)
            return "mouse";
        if (icon.indexOf("keyboard") >= 0)
            return "keyboard";
        if (icon.indexOf("phone") >= 0)
            return "smartphone";
        if (icon.indexOf("audio") >= 0)
            return "speaker";
        if (icon.indexOf("gaming") >= 0 || icon.indexOf("joystick") >= 0)
            return "sports_esports";
        if (icon.indexOf("computer") >= 0)
            return "computer";
        return "bluetooth";
    }
}
