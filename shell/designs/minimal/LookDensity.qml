import Quickshell
import QtQuick
import "../../core"

// Sets Look.density from `[look] density` (166 DS2, an experiment):
// "compact", or "auto" while every screen is smaller than
// `[look] compact_below` (1600 × 1000 logical px by default: a laptop
// alone; docked to a larger screen it stays comfortable, one density for
// all screens). A kit without density (an older one) is left alone.
QtObject {
    id: root

    readonly property string wanted: Daemon.state?.look?.density ?? "comfortable"
    readonly property var below: Daemon.state?.look?.compact_below ?? ({
            width: 1600,
            height: 1000
        })
    readonly property bool small: {
        const s = Quickshell.screens;
        return s.length > 0 && s.every(m => m.width < root.below.width || m.height < root.below.height);
    }
    readonly property string density: wanted === "compact" || (wanted === "auto" && small) ? "compact" : "comfortable"

    function apply(): void {
        if ("density" in Look)
            Look.density = root.density;
    }
    onDensityChanged: apply()
    Component.onCompleted: apply()
}
