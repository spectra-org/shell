import QtQuick
import "../../../modules/plugins"

// Every plugin's window (185 PY1): made on its first open, hidden on close,
// made anew when the plugin restarts (its rev). One per plugin.
Item {
    id: root

    // name -> opened once (since its last restart)
    property var made: ({})
    readonly property var keys: {
        const q = Plugins.info.qml ?? {};
        return Object.keys(q).filter(n => q[n].window).map(n => n + "#" + (q[n].rev ?? 0));
    }

    Connections {
        target: PluginPlaces
        function onWindowsChanged(): void {
            const m = Object.assign({}, root.made);
            for (const n in PluginPlaces.windows)
                if (PluginPlaces.windows[n])
                    m[n] = true;
            root.made = m;
        }
    }

    Repeater {
        model: root.keys
        delegate: Loader {
            id: ld
            required property string modelData
            readonly property string name: modelData.slice(0, modelData.lastIndexOf("#"))
            active: root.made[name] === true
            sourceComponent: PluginWindow {
                name: ld.name
            }
        }
    }
}
