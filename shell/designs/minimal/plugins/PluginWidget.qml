import QtQuick
import Quickshell.Wayland
import ".."

// A QML plugin's desktop widget (184): its card (PluginCard), placed like
// every widget (DesktopWidget, `[plugins.<name>.widget]`).
//   name: the plugin; conf: its widget table ({position, monitor, follow, size})
DesktopWidget {
    id: widget

    property string name: ""
    property var conf: ({})

    group: "plugin-" + name
    homeSpot: conf.position ?? "top-right"
    cardWidth: conf.size ?? 320
    follow: conf.follow ?? "covered"
    card: box
    WlrLayershell.namespace: "spectra-plugin-widget"

    PluginCard {
        id: box
        width: widget.cardWidth
        name: widget.name
        monitor: widget.screenName
    }
}
