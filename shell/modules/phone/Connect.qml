pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import "../../core"
import "connect.js" as P

// The devices (170, 175): state.connect from the daemon (devices and their
// state; never an SMS) and the actions, which the daemon's connect client
// carries out through the connect app. Data only, no visuals.
Singleton {
    id: root

    // Equal to ConnectInfo::default(), used without a daemon.
    readonly property var defaultInfo: ({
            enable: false,
            available: false,
            look: "devices",
            away: "show",
            max_rows: 6,
            devices: []
        })
    readonly property var info: Daemon.state?.connect ?? defaultInfo
    readonly property bool enabled: info.enable === true

    // The device last chosen in the menu (an id), for this session: the
    // menu opens on it while the main device is not in reach.
    property string chosen: ""

    // The launcher's device row asks the bar on `monitor` to open the menu.
    signal popoutRequested(string monitor)

    // ping | ring | share | run | pair | accept | reject | unpair | refresh |
    // messages | open,
    // to `device` (an id; "" the first in reach), `arg` the file or link to
    // send, the command's key, or the window's page (open).
    function act(op: string, device: string, arg: string): void {
        Daemon.send({
            type: "connect",
            op: op,
            device: device ?? "",
            arg: arg ?? ""
        });
    }

    // The connect window, on `device` ("" as it is) and `page` ("" as it is).
    function open(device: string, page: string): void {
        act("open", device, page);
    }

    // Send file: the connect service opens the desktop's file chooser (the
    // XDG portal) and sends what is picked to `device` ("" the first in reach).
    function sendFile(device: string): void {
        act("share", device, "");
    }

    // A launcher row (connect.js rows) carried out.
    function run(row: var): void {
        switch (row.op) {
        case "send":
            sendFile(row.device ?? "");
            break;
        case "popout":
            popoutRequested(row.monitor ?? "");
            break;
        default:
            act(row.op, row.device, row.arg ?? "");
        }
    }

    // The launcher's rows for the devices (PF3), as the daemon's rows (id,
    // name, description, icon, keywords) with the action in `extra`; none
    // while off.
    readonly property var commands: enabled ? P.rows(info).map(r => ({
                id: r.id,
                name: r.name,
                description: r.description,
                icon: r.icon,
                keywords: r.keywords,
                section: "connect",
                extra: r
            })) : []
}
