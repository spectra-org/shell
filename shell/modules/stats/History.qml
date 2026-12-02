pragma Singleton

import Quickshell
import QtQuick
import "../../core"

// The last `size` gaming-stats samples per value, oldest first; a
// value is a percentage or null. Kept by the daemon, one per 2 s tick
// while game mode is on, so they survive the game leaving the screen (a
// session, `[gaming] session_grace_s`) and a shell reload. No visuals.
Singleton {
    readonly property int size: 60
    readonly property var cpu: Daemon.state?.stats?.history?.cpu ?? []
    readonly property var gpu: Daemon.state?.stats?.history?.gpu ?? []
    readonly property var ram: Daemon.state?.stats?.history?.ram ?? []
}
