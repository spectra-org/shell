import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import "shell/core"
import "shell/modules/media"

// focus.sh's probe: once the daemon answers and the fake
// player is there, does what the "Playing in" row's click does
// (Media.focusPlayer) and prints "FOCUS SENT".
ShellRoot {
    Timer {
        interval: 250
        repeat: true
        running: true
        property bool done: false
        onTriggered: {
            const p = Mpris.players.values[0] ?? null;
            if (done || !p || !Daemon.connected)
                return;
            done = true;
            Media.focusPlayer(p);
            console.log("FOCUS SENT " + p.identity);
        }
    }
}
