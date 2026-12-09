//@ pragma UseQApplication
// Forwarder: the music app lives in spectra-org/music/shell/music-app.qml. An app
// still running from this path reloads into this file, starts the real app
// with the same Quickshell and quits (the new one starts 2 s later: both share
// the shell id spectra-music, and a new app that sees the old one yields).
// Remove once no such app runs.
import Quickshell
import Quickshell.Io
import QtQuick
import "core"

ShellRoot {
    FileView {
        id: cmdline
        path: "/proc/self/cmdline"
        blockLoading: true
    }
    // Qt.quit() is not heard while a reload loads this file: a moment later.
    Timer {
        id: quit
        interval: 500
        onTriggered: Qt.quit()
    }
    Component.onCompleted: {
        const qs = (cmdline.text() ?? "").split("\0")[0] || "qs";
        const s = Quickshell.shellDir.replace(/\/+$/, "");
        const entry = s.substring(0, s.lastIndexOf("/")) + "/apps/music/shell/music-app.qml";
        const log = Paths.stateDir + "/music";
        console.log("music: the app moved to " + entry + "; starting it there");
        Quickshell.execDetached(AppScope.command("spectra-music", ["sh", "-c", "mkdir -p \"$3\" && sleep 2 && exec \"$1\" -p \"$2\" >\"$3/app.log\" 2>&1", "sh", qs, entry, log]));
        quit.start();
    }
}
