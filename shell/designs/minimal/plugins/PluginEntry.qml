import QtQuick
import "../../../core"
import "../../../modules/plugins"
import ".."
import "../blocks"

// A QML plugin's bar entry (184, `plugin:<name>`): its bar slot, centred
// and cut to the bar's width. A slot that failed keeps a placeholder glyph
// (its reason in Settings › Plugins). With a popout slot the plugin's
// `plugin.openPopout()` pins it here.
//   name:    the plugin's name
//   monitor: this bar's screen
//   popouts: the bar's BarPopoutState (null: no popout, e.g. the gallery)
Item {
    id: root

    property string name: ""
    property string monitor: ""
    property var popouts: null

    readonly property string key: "plugin:" + name
    readonly property bool hasPopout: (Plugins.qml(name)?.slots?.popout ?? "") !== ""
    // Not loaded yet, or nothing to load (no bar slot): no layout space.
    readonly property bool empty: slot.item === null && !slot.failed

    implicitHeight: slot.item !== null ? slot.item.implicitHeight : slot.failed ? Look.barWsSlot : 0

    function centre(): real {
        return root.mapToItem(null, 0, root.height / 2).y;
    }

    // A command or keybind opens it on the focused screen's bar (185).
    Connections {
        target: PluginPlaces
        enabled: root.popouts !== null && root.hasPopout
        function onPopoutAskChanged(): void {
            const a = PluginPlaces.popoutAsk;
            if (a && a.name === root.name && a.screen === root.monitor)
                slot.popout.open();
        }
    }

    PluginSlot {
        id: slot
        name: root.name
        slot: "bar"
        monitor: root.monitor
        host: holder
        popout: root.popouts !== null && root.hasPopout ? {
            open: () => root.popouts.pin("plugin", root.key, root.name, root.centre()),
            close: () => root.popouts.close()
        } : null
    }

    Item {
        id: holder
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(slot.item?.implicitWidth ?? 0, Look.barPillWidth)
        height: root.height
        clip: true

        Binding {
            target: slot.item
            property: "width"
            value: holder.width
            when: slot.item !== null
        }
        Binding {
            target: slot.item
            property: "height"
            value: holder.height
            when: slot.item !== null
        }
    }

    Icon {
        anchors.centerIn: parent
        visible: slot.failed
        name: "extension_off"
        size: Look.barIconSize
        color: Theme.error
    }

    Accessible.role: Accessible.Button
    Accessible.name: root.name + (slot.failed ? ", failed" : "")
}
