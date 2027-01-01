pragma Singleton

import Quickshell
import QtQuick
import "../../core"

// Airplane mode's switch, through the daemon: radios@1 carries its state but
// has no command for it yet.
Singleton {
    function setAirplane(on: bool): void {
        Daemon.send({
            type: "airplane",
            on: on
        });
    }
}
