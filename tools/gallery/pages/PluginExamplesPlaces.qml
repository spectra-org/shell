import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/plugins"
import "../shell/designs/minimal/settings"
import "../shell/modules/plugins"

// The example plugins' places (185; the docs site's Plugins page): Settings
// › Plugins with each example chosen (its declared settings as read-only
// rows; PZ1), and disk-usage's window (PY1: Spectra's header, its
// Window.qml with the folders its program measured). The state is what the
// real daemon made of them (PluginExamples, $GALLERY_PLUGINS). Cells:
// settings-<name>, window-disk-usage.
Page {
    id: page

    readonly property var galleryState: PluginExamples.ready ? {
        plugins: PluginExamples.state
    } : ({})

    Component.onCompleted: Plugins.localRun = PluginExamples.run
    Component.onDestruction: Plugins.localRun = null

    component Cell: Column {
        id: cell
        property string label: ""
        property real w: 0
        property real h: 0
        default property alias body: holder.data
        spacing: Look.space.sm
        Label {
            role: "caption"
            text: cell.label
        }
        Item {
            id: holder
            width: cell.w
            height: cell.h
            clip: true
            Component.onCompleted: Cells.add(cell.label, this)
        }
    }

    Column {
        spacing: Look.space.xl

        Text {
            visible: !PluginExamples.ready
            text: "no example plugins: set GALLERY_PLUGINS (tools/gallery/plugin-examples.sh)"
            color: Theme.error
        }

        Grid {
            columns: 2
            spacing: Look.space.xl

            Repeater {
                model: ["disk-usage", "git-repos", "vpn-switch", "world-clock"]
                Cell {
                    required property string modelData
                    label: "settings-" + modelData
                    w: 820
                    h: 420
                    Surface {
                        anchors.fill: parent
                        level: "normal"
                        SettingsPlugins {
                            x: Look.space.xl
                            y: Look.space.xl
                            width: parent.width - 2 * Look.space.xl
                            height: parent.height - 2 * Look.space.xl
                            selected: modelData
                        }
                    }
                }
            }
        }

        Cell {
            label: "window-disk-usage"
            w: 1000
            h: 660
            PluginWindowFrame {
                anchors.fill: parent
                name: "disk-usage"
                icon: "donut_large"
                title: "Disk usage"
            }
        }
    }
}
