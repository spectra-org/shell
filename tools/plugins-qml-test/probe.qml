import Quickshell
import QtQuick
import "shell/modules/plugins"

// Loads every QML plugin the daemon hands over (state.plugins.qml) into its
// bar slot through the real loader, as the bar does; the daemon turns the
// reports into health (run.sh checks them). Quits after PROBE_SECONDS.
ShellRoot {
    Item {
        id: hostItem
    }

    Instantiator {
        model: Object.keys(Plugins.info.qml ?? {})

        PluginSlot {
            required property string modelData
            name: modelData
            slot: "bar"
            monitor: "DP-1"
            host: hostItem
        }
    }

    Timer {
        interval: 1000 * Number(Quickshell.env("PROBE_SECONDS") || "8")
        running: true
        onTriggered: Qt.quit()
    }
}
