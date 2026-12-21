import QtQuick
import "../../../core"
import "../../../modules/plugins"
import ".."
import "../blocks"

// A QML plugin's popout slot inside BarPopout (184); a failed one says so.
//   name: the plugin; monitor: the bar's screen; popouts: its BarPopoutState
Item {
    id: root

    property string name: ""
    property string monitor: ""
    property var popouts: null

    readonly property real naturalWidth: Math.min(Look.barPopoutMaxWidth - 2 * Look.padding, Math.max(slot.item?.implicitWidth ?? 0, failedLabel.implicitWidth))

    implicitWidth: naturalWidth
    implicitHeight: slot.failed ? failedLabel.implicitHeight : slot.item?.implicitHeight ?? 0

    PluginSlot {
        id: slot
        name: root.name
        slot: "popout"
        monitor: root.monitor
        host: root
        popout: root.popouts !== null ? {
            open: () => {},
            close: () => root.popouts.close()
        } : null
    }

    Label {
        id: failedLabel
        visible: slot.failed
        width: Look.barPopoutMaxWidth - 2 * Look.padding
        role: "body"
        color: Theme.onSurfaceVariant
        wrapMode: Text.Wrap
        text: root.name + " failed to load: Settings › Plugins says why."
    }
}
