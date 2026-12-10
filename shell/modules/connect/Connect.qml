pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import "../../core"
import "connect.js" as P

// The phone (170): state.connect from the daemon (devices and their state;
// never an SMS) and the actions, which the daemon's connect client carries
// out through the connect app. Data only, no visuals.
Singleton {
    id: root

    // Equal to ConnectInfo::default(), used without a daemon.
    readonly property var defaultInfo: ({
            enable: false,
            available: false,
            device: "",
            devices: []
        })
    readonly property var info: Daemon.state?.connect ?? defaultInfo
    // The phone the bar, the lock and the launcher show (null: none paired).
    readonly property var main: P.main(info)
    readonly property bool enabled: info.enable === true

    // The launcher's phone row asks the bar on `monitor` to open the popout.
    signal popoutRequested(string monitor)

    // ping | ring | share | run | pair | accept | reject | messages, to `device`
    // (an id; "" the main one), `arg` the file or link to send or the
    // command's key.
    function act(op: string, device: string, arg: string): void {
        Daemon.send({
            type: "connect",
            op: op,
            device: device ?? "",
            arg: arg ?? ""
        });
    }

    // Send file (PP1, PF3): Files opens; its "Send to <phone>" (Files' menu,
    // `g p`) sends the selection. The shell has no file chooser of its own.
    function sendFile(): void {
        Quickshell.execDetached(["spectra-files", "app", "open"]);
    }

    // A launcher row (connect.js rows) carried out.
    function run(row: var): void {
        switch (row.op) {
        case "send":
            sendFile();
            break;
        case "popout":
            popoutRequested(row.monitor ?? "");
            break;
        default:
            act(row.op, row.device, row.arg ?? "");
        }
    }

    // The launcher's commands for the phone (PF3), as the daemon's rows
    // (id, name, description, icon, keywords) with the action in `extra`;
    // none while off.
    readonly property var commands: enabled ? P.rows(main, true).map(r => ({
                id: r.id,
                name: r.name,
                description: r.description,
                icon: r.icon,
                keywords: r.keywords,
                section: "connect",
                extra: r
            })) : []
}
