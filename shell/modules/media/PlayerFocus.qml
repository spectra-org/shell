import QtQuick
import Quickshell.Io
import "../../core"

// Takes you to a player's window: MPRIS Raise when the player offers it,
// and always the daemon's `focus_app`: the window of the pid behind the
// player's D-Bus name, else its desktop entry as class. Only on a click
// by you.
//   open(player)
Item {
    id: root

    function open(p) {
        if (!p)
            return;
        if (p.canRaise)
            p.raise();
        const name = p.dbusName ?? "";
        const classes = [p.desktopEntry ?? "", p.identity ?? ""].filter(c => c !== "");
        if (name === "" || lookup.running) {
            Daemon.send({
                type: "focus_app",
                classes: classes
            });
            return;
        }
        lookup.classes = classes;
        lookup.command = ["dbus-send", "--session", "--print-reply", "--reply-timeout=800", "--dest=org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus.GetConnectionUnixProcessID", "string:" + name];
        lookup.running = true;
    }

    Process {
        id: lookup
        property var classes: []
        stdout: StdioCollector {
            onStreamFinished: {
                const m = /uint32\s+(\d+)/.exec(text);
                const msg = {
                    type: "focus_app",
                    classes: lookup.classes
                };
                if (m)
                    msg.pid = Number(m[1]);
                Daemon.send(msg);
            }
        }
    }
}
