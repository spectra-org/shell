pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick

// App icons by name, with Spectra's own apps in the theme's colours:
// spectra-theming's `icons` target writes them into its own icon theme and
// lists each in its manifest with a hash. While listed, `source` gives that
// file with the hash in the URL, so a new colour loads a new image instead
// of Qt's cached one; else the icon theme's (the packaged icon). Data only.
Singleton {
    id: root

    readonly property string dir: Paths.stateDir + "/theming"
    // Icon name → its file and hash, from the manifest.
    property var themed: ({})
    property bool present: false

    // A URL for an Image, "" when the icon is nowhere.
    function source(name: string): string {
        const t = root.themed[name];
        if (t !== undefined)
            return "file://" + root.dir + "/" + t.file + "?v=" + t.hash;
        return name === "" ? "" : Quickshell.iconPath(name, true);
    }

    function read(text: string): void {
        const next = {};
        try {
            for (const e of JSON.parse(text).files ?? []) {
                const target = String(e.target ?? "");
                if (target.startsWith("icons:") && typeof e.file === "string" && !e.file.includes(".."))
                    next[target.slice(6)] = {
                        file: e.file,
                        hash: String(e.hash ?? "")
                    };
            }
        } catch (err) {}
        if (JSON.stringify(next) !== JSON.stringify(root.themed))
            root.themed = next;
    }

    FileView {
        id: manifest
        path: root.dir + "/manifest.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            root.present = true;
            root.read(text());
        }
        onLoadFailed: {
            root.present = false;
            root.read("{}");
        }
    }
    // Theming may start (or come back) after the shell.
    Timer {
        interval: 5000
        repeat: true
        running: !root.present
        onTriggered: manifest.reload()
    }
}
