pragma Singleton

import Quickshell
import Quickshell.Networking
import QtQuick
import "../../core"

// Wi-Fi from NetworkManager through Quickshell.Networking (166 NW3).
// Data only. `view` is a plain object a design draws (the gallery passes
// its own); the functions act on the live networks by name. The password
// goes from the popout's field straight to NetworkManager
// (connectWithPsk): never to the daemon, a file or a log.
//   view: {present, enabled, hardware, connectivity ("full"|"limited"|
//          "portal"|"none"|"unknown"), wired ({speed} or null), scanning,
//          current ({name, signal 0-1, connecting, secure, known} or null),
//          networks ([{name, signal, secure, known}] by saved, then signal),
//          failed ({name, wrongPassword} or null)}
Singleton {
    id: root

    readonly property var wifiDevice: {
        const ds = Networking.devices?.values ?? [];
        for (const d of ds)
            if (d.type === DeviceType.Wifi)
                return d;
        return null;
    }
    readonly property var wiredDevice: {
        const ds = Networking.devices?.values ?? [];
        for (const d of ds)
            if (d.type === DeviceType.Wired && d.connected)
                return d;
        return null;
    }
    readonly property bool present: wifiDevice !== null
    // The last failed connection: {name, wrongPassword}; cleared on a new try.
    property var failed: null

    // The gallery's fake Wi-Fi (the shape of `view`); null: the live one.
    property var fake: null
    readonly property var view: fake ?? live
    readonly property var live: ({
            present: root.present,
            enabled: Networking.wifiEnabled && !(Daemon.state?.radios?.wifi?.soft ?? false),
            hardware: Networking.wifiHardwareEnabled,
            connectivity: root.connectivityName(Networking.connectivity),
            wired: root.wiredDevice ? {
                speed: root.wiredDevice.linkSpeed ?? 0
            } : null,
            scanning: root.wifiDevice?.scannerEnabled ?? false,
            current: root.currentOf(root.wifiDevice),
            networks: root.listOf(root.wifiDevice),
            failed: root.failed
        })

    function connectivityName(c: int): string {
        if (c === NetworkConnectivity.Full)
            return "full";
        if (c === NetworkConnectivity.Limited)
            return "limited";
        if (c === NetworkConnectivity.Portal)
            return "portal";
        if (c === NetworkConnectivity.None)
            return "none";
        return "unknown";
    }

    function secure(n: var): bool {
        return n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Owe;
    }

    function entry(n: var): var {
        return {
            name: n.name,
            signal: n.signalStrength ?? 0,
            secure: root.secure(n),
            known: n.known,
            connecting: n.state === ConnectionState.Connecting
        };
    }

    function currentOf(d: var): var {
        for (const n of d?.networks?.values ?? [])
            if (n.connected || n.state === ConnectionState.Connecting)
                return entry(n);
        return null;
    }

    // Everything but the current one; saved ones in range first, then by
    // signal. Saved ones out of range (signal 0) last.
    function listOf(d: var): var {
        const cur = currentOf(d);
        const out = (d?.networks?.values ?? []).filter(n => n.name !== "" && n.name !== cur?.name).map(entry);
        const rank = n => (n.known && n.signal > 0 ? 2 : 0) + (n.signal > 0 ? 1 : 0);
        out.sort((a, b) => rank(b) - rank(a) || b.signal - a.signal);
        return out;
    }

    function byName(name: string): var {
        for (const n of wifiDevice?.networks?.values ?? [])
            if (n.name === name)
                return n;
        return null;
    }

    // Wi-Fi on: also lifts rfkill's block (airplane mode stays on).
    function setEnabled(on: bool): void {
        if (on && (Daemon.state?.radios?.wifi?.soft ?? false))
            Daemon.send({
                type: "radio_block",
                radio: "wifi",
                blocked: false
            });
        Networking.wifiEnabled = on;
    }

    // NetworkManager scans while the popout is open.
    function scan(on: bool): void {
        if (wifiDevice && fake === null)
            wifiDevice.scannerEnabled = on;
    }

    // A saved or open network; `psk` for a new secured one.
    function connect(name: string, psk: string): void {
        const n = byName(name);
        if (!n)
            return;
        failed = null;
        if (psk !== "")
            n.connectWithPsk(psk);
        else
            n.connect();
    }

    function disconnect(name: string): void {
        byName(name)?.disconnect();
    }

    function forget(name: string): void {
        byName(name)?.forget();
    }

    // The captive portal's sign-in page, in the browser (its own scope).
    function openPortal(url: string): void {
        AppScope.openUrl(url);
    }

    Instantiator {
        model: root.wifiDevice?.networks ?? null

        delegate: Connections {
            required property var modelData
            target: modelData

            function onConnectionFailed(reason: int): void {
                root.failed = {
                    name: modelData.name,
                    wrongPassword: reason === ConnectionFailReason.NoSecrets || reason === ConnectionFailReason.WifiClientFailed || reason === ConnectionFailReason.WifiAuthTimeout
                };
            }
        }
    }
}
