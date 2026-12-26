import Quickshell
import Quickshell.Networking
import QtQuick
import Spectra.Contracts
import "item.js" as Item

// network@1 from NetworkManager through Quickshell.Networking (166 NW3).
// The password goes from `connect` straight to NetworkManager
// (connectWithPsk): never to the daemon, a file, a log or the state.
NetworkProvider {
    id: root

    node: "network"

    // rfkill's Wi-Fi block (airplane mode) from radios@1.
    readonly property Radios radios: Radios {
        node: "network"
    }
    readonly property bool softBlocked: root.radios.state?.wifi?.soft ?? false

    // The bar's Wi-Fi item; its only action, the popout, is the host's.
    readonly property IndicatorProvider indicator: IndicatorProvider {
        node: "network"
        state: ({
                items: Item.items(root.state, root.radios.state?.airplane ?? root.softBlocked)
            })
    }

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
    // The last failed connection: {name, wrongPassword}; cleared on a new try.
    property var failed: null

    state: ({
            present: root.wifiDevice !== null,
            enabled: Networking.wifiEnabled && !root.softBlocked,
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

    function entry(n: var): var {
        return {
            name: n.name,
            signal: n.signalStrength ?? 0,
            secure: n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Owe,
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

    onSetEnabledRequested: (on, reply) => {
        if (on && root.softBlocked)
            root.radios.block("wifi", false);
        Networking.wifiEnabled = on;
    }

    onScanRequested: (on, reply) => {
        if (!root.wifiDevice)
            return root.fail(reply, "no Wi-Fi device");
        root.wifiDevice.scannerEnabled = on;
    }

    onConnectRequested: (name, psk, reply) => {
        const n = root.byName(name);
        if (!n)
            return root.fail(reply, "no network " + name);
        root.failed = null;
        if (psk !== "")
            n.connectWithPsk(psk);
        else
            n.connect();
    }

    onDisconnectRequested: (name, reply) => {
        const n = root.byName(name);
        if (!n)
            return root.fail(reply, "no network " + name);
        n.disconnect();
    }

    onForgetRequested: (name, reply) => {
        const n = root.byName(name);
        if (!n)
            return root.fail(reply, "no network " + name);
        n.forget();
    }

    readonly property Instantiator failures: Instantiator {
        model: root.wifiDevice?.networks ?? null

        delegate: Connections {
            required property var modelData
            target: modelData

            function onConnectionFailed(reason: int): void {
                const wrong = reason === ConnectionFailReason.NoSecrets || reason === ConnectionFailReason.WifiClientFailed || reason === ConnectionFailReason.WifiAuthTimeout;
                root.failed = {
                    name: modelData.name,
                    wrongPassword: wrong
                };
                root.connectionFailed(modelData.name, wrong);
            }
        }
    }
}
