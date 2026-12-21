pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// The example plugins (the plugins repo) as the real daemon ran them:
// state.plugins from $GALLERY_PLUGINS/state.json (plugin-examples.sh), and
// their `run` calls answered here (world-clock asks `date`). Gallery only.
//   ready: the state was read; state: state.plugins; dir: GALLERY_PLUGINS
Singleton {
    id: root

    readonly property string dir: Quickshell.env("GALLERY_PLUGINS") || ""
    readonly property var state: {
        if (dir === "" || file.text() === "")
            return null;
        try {
            return JSON.parse(file.text());
        } catch (e) {
            console.warn("PluginExamples: " + e);
            return null;
        }
    }
    readonly property bool ready: state !== null

    // Plugins.localRun: runs the argv here and answers done(code, lines, error).
    function run(argv: var, done: var): void {
        const p = runner.createObject(root, {
            command: argv
        });
        p.done = done;
        p.running = true;
    }

    property FileView file: FileView {
        path: root.dir === "" ? "" : root.dir + "/state.json"
        blockLoading: true
    }

    property Component runner: Component {
        Process {
            id: proc
            property var done: null
            stdout: StdioCollector {
                id: out
            }
            stderr: StdioCollector {
                id: err
            }
            onExited: code => {
                const lines = out.text.split("\n").filter(l => l !== "");
                if (proc.done)
                    proc.done(code, lines, err.text.trim());
                proc.destroy();
            }
        }
    }
}
