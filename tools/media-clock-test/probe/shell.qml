import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import "shell/modules/media"

// Logs what the media widget would show for the first MPRIS player every
// 250 ms: Spectra's position and length (Media.positionOf,
// lengthOf) beside Quickshell's own values, as
//   CLOCK <epoch ms> <title> pos=<s> len=<s> qsPos=<s|-> qsLen=<s|->
ShellRoot {
    Timer {
        interval: 250
        repeat: true
        running: true
        onTriggered: {
            const p = Mpris.players.values[0] ?? null;
            if (!p)
                return;
            const f = v => v < 0 ? "-" : v.toFixed(1);
            console.log("CLOCK " + Date.now() + " " + (p.trackTitle || "?").replace(/ /g, "_") + " pos=" + f(Media.positionOf(p)) + " len=" + f(Media.lengthOf(p)) + " qsPos=" + (p.positionSupported ? p.position.toFixed(1) : "-") + " qsLen=" + (p.lengthSupported ? p.length.toFixed(1) : "-"));
        }
    }
}
