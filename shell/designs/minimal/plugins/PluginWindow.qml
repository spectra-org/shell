import QtQuick
import "../../../core"
import "../../../modules/plugins"
import ".."
import "../blocks"

// A plugin's window (185 PY1): an app window like Settings (floats or
// tiles, Alt-Tab, rules by its title); Spectra draws the header (glyph,
// title, the plugin's name), the plugin's `window` slot the rest.
//   name: the plugin's
AppWindow {
    id: win

    property string name: ""
    readonly property var spec: Plugins.qml(name)?.window ?? null
    readonly property var size: spec?.size ?? null

    title: spec?.title || name
    open: PluginPlaces.windowOpen(name)
    decorations: Daemon.state?.window?.decorations ?? "auto"
    mode: spec?.mode === "tile" ? "tile" : "float"
    preferred: size ? Qt.size(Math.max(480, size[0]), Math.max(360, size[1])) : Qt.size(1000, 660)
    minimum: Qt.size(480, 360)
    onCloseRequested: PluginPlaces.closeWindow(name)

    PluginWindowFrame {
        anchors.fill: parent
        name: win.name
        icon: win.spec?.icon || "extension"
        title: win.title
    }
}
