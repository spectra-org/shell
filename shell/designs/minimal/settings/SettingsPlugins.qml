pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import "../../../modules/plugins"
import ".."
import "../blocks"
import "plugins"

// Settings › Plugins (185 PZ1): read-only, what the config turns on. The
// plugin list on the left (PluginList), the chosen one's detail beside it
// (PluginDetail: health, log, Restart, its declared settings as
// read-only rows, where it shows, its own Settings.qml). A failed plugin is
// chosen first. Without plugins a short note.
//   info: state.plugins (default: live); selected: the chosen plugin's name
Item {
    id: root

    property var info: Plugins.info
    property string selected: ""

    readonly property var list: info.list ?? []
    readonly property bool fill: list.length === 0
    readonly property var current: {
        const failed = p => p.health === "stopped" || p.health === "incompatible";
        return list.find(p => p.name === selected) ?? list.find(failed) ?? list[0] ?? null;
    }

    implicitHeight: list.length > 0 ? Math.max(side.implicitHeight, detail.implicitHeight) + foot.height + Look.space.lg : 0

    SettingsNotice {
        visible: root.list.length === 0
        anchors.fill: parent
        icon: "extension_off"
        title: "No plugins"
        text: "Plugins come from [plugins.<name>] in your config (a folder with a plugin.toml), command modules from [[bar.custom]]; place them with plugin:<name> or custom:<name>."
    }

    PluginList {
        id: side
        visible: root.list.length > 0
        width: 13 * Look.space.lg
        list: root.list
        selected: root.current?.name ?? ""
        onChose: name => root.selected = name
    }

    PluginDetail {
        id: detail
        visible: root.current !== null
        anchors.left: side.right
        anchors.leftMargin: Look.space.lg
        anchors.right: parent.right
        p: root.current ?? ({})
        info: root.info
    }

    Label {
        id: foot
        visible: root.list.length > 0
        anchors.bottom: parent.bottom
        width: parent.width
        role: "caption"
        color: Theme.outline
        wrapMode: Text.Wrap
        text: "Read-only: plugins and their settings come from your config. spectra plugin list shows the same."
    }
}
