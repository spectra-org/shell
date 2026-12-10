pragma Singleton

import Quickshell
import QtQuick
import "../../core"

// Airplane mode and the radios' rfkill blocks, from the daemon
// (state.radios, 166 AP1). Data only.
Singleton {
    id: root

    readonly property var info: Daemon.state?.radios ?? null
    // rfkill is there: airplane mode can be switched.
    readonly property bool available: info?.rfkill ?? false
    readonly property bool airplane: info?.airplane ?? false
    readonly property bool wifiBlocked: info?.wifi?.soft ?? false
    readonly property bool bluetoothBlocked: info?.bluetooth?.soft ?? false
    // {device, step ("working"|"confirm"|"display"|"failed"), passkey, error} or null.
    readonly property var pairing: info?.pairing ?? null

    function setAirplane(on: bool): void {
        Daemon.send({
            type: "airplane",
            on: on
        });
    }

    // Lifts one radio's soft block ("wifi" | "bluetooth"); airplane mode stays.
    function unblock(radio: string): void {
        Daemon.send({
            type: "radio_block",
            radio: radio,
            blocked: false
        });
    }
}
