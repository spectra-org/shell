import QtQuick
import "../../../core"
import "../../../modules/plugins"
import ".."
import "../blocks"

// A QML plugin's widget slot in its card (PluginWidget's content); a
// failed slot keeps the card with a placeholder glyph.
//   name: the plugin; monitor: its screen
Surface {
    id: box

    property string name: ""
    property string monitor: ""

    height: Math.max(Look.control.lg, (slot.item?.implicitHeight ?? 0)) + 2 * Look.padding
    radius: Look.radiusLarge
    floating: true

    Item {
        id: holder
        x: Look.padding
        y: Look.padding
        width: box.width - 2 * Look.padding
        height: box.height - 2 * Look.padding
        clip: true
    }
    Icon {
        anchors.centerIn: parent
        visible: slot.failed
        name: "extension_off"
        color: Theme.error
    }

    PluginSlot {
        id: slot
        name: box.name
        slot: "widget"
        monitor: box.monitor
        host: holder
    }
}
