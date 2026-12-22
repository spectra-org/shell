pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../../core"
import "../../../../modules/plugins"
import "../.."
import "../../blocks"

// One plugin in Settings › Plugins (185 PZ1): its name, version · api,
// description · source and status; a strip with since, Restart and Open
// log; why it isn't running and the log's last lines; "Set in your config"
// with its declared settings (PluginSettingRow, read-only); where it shows
// (its slots, its launcher commands); its own Settings.qml below. While
// sharing a private module's command, reason and log hide.
//   p: a state.plugins.list entry; info: state.plugins
ColumnLayout {
    id: root

    property var p: ({})
    property var info: Plugins.info

    readonly property bool failed: p.health === "stopped" || p.health === "incompatible"
    readonly property bool hidden: Plugins.sharing && (info.modules?.[p.name]?.private ?? true)
    readonly property var commands: (info.commands ?? []).filter(c => c.plugin === p.name)

    function statusWord(): string {
        switch (p.health) {
        case "running":
            return p.program ? "Running" : "Loaded";
        case "starting":
            return "Starting";
        case "backing_off":
            return "Retrying";
        case "stopped":
            return "Stopped";
        case "incompatible":
            return "Not loaded";
        default:
            return p.placed ? "Off" : "Off · placed nowhere";
        }
    }
    function since(): string {
        return p.since ? Qt.formatTime(new Date(p.since * 1000), "hh:mm") : "";
    }
    function places(): string {
        const out = [];
        for (const s of p.slots ?? [])
            out.push(s === "bar" ? "Bar: plugin:" + p.name : s);
        if (commands.length > 0)
            out.push("launcher: " + commands.length + (commands.length === 1 ? " command" : " commands"));
        return out.join(" · ");
    }

    spacing: Look.space.md

    RowLayout {
        Layout.fillWidth: true
        spacing: Look.space.md
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Label {
                Layout.fillWidth: true
                role: "title"
                elide: Text.ElideRight
                text: root.p.name + (root.p.version ? "  " : "")
                Label {
                    anchors.left: parent.left
                    anchors.leftMargin: parent.contentWidth
                    anchors.baseline: parent.baseline
                    role: "caption"
                    color: Theme.outline
                    text: [root.p.version, root.p.api ? "api " + root.p.api : ""].filter(s => s).join(" · ")
                }
            }
            Label {
                visible: text !== ""
                Layout.fillWidth: true
                role: "caption"
                color: Theme.onSurfaceVariant
                elide: Text.ElideRight
                text: root.p.description ?? ""
            }
            Label {
                Layout.fillWidth: true
                role: "caption"
                color: Theme.outline
                elide: Text.ElideMiddle
                text: root.p.source ?? ""
            }
        }
        Chip {
            kind: root.failed ? "outline" : "tonal"
            icon: root.p.health === "running" ? "check" : root.failed ? "close" : "radio_button_unchecked"
            text: root.statusWord()
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: strip.implicitHeight + 2 * Look.space.sm
        radius: Look.radiusSmall
        color: Look.surfaceColor("high")
        RowLayout {
            id: strip
            x: Look.space.md
            width: parent.width - 2 * Look.space.md
            anchors.verticalCenter: parent.verticalCenter
            spacing: Look.space.sm
            Icon {
                visible: root.since() !== ""
                name: "schedule"
                size: Look.icon.sm
                color: Theme.outline
            }
            Label {
                Layout.fillWidth: true
                role: "caption"
                color: Theme.onSurfaceVariant
                text: root.since() !== "" ? "since " + root.since() : ""
            }
            Button {
                kind: "tonal"
                size: "sm"
                icon: "restart_alt"
                text: "Restart"
                enabled: root.p.placed || (root.p.program === "running" && root.p.health !== "off")
                onClicked: Plugins.act("restart", root.p.name)
            }
            Button {
                kind: "tonal"
                size: "sm"
                icon: "description"
                text: "Open log"
                onClicked: Plugins.act("log", root.p.name)
            }
        }
    }

    Label {
        visible: (root.p.reason ?? "") !== ""
        Layout.fillWidth: true
        role: "body"
        wrapMode: Text.Wrap
        color: root.failed ? Theme.error : Theme.onSurface
        text: root.hidden ? "Hidden while sharing" : (root.p.reason ?? "") + (root.p.retry_s ? " · next try in " + root.p.retry_s + " s (" + root.p.tries + "/" + root.p.max_tries + ")" : "")
    }
    Rectangle {
        visible: (root.p.tail ?? []).length > 0 && !root.hidden && root.p.health !== "running"
        Layout.fillWidth: true
        implicitHeight: tail.implicitHeight + 2 * Look.space.md
        radius: Look.radiusSmall
        color: Theme.surfaceContainerLowest
        Label {
            id: tail
            x: Look.space.md
            y: Look.space.md
            width: parent.width - 2 * Look.space.md
            role: "caption"
            wrapMode: Text.WrapAnywhere
            text: (root.p.tail ?? []).join("\n")
        }
    }

    RowLayout {
        visible: (root.p.settings ?? []).length > 0
        Layout.fillWidth: true
        spacing: Look.space.sm
        Icon {
            name: "lock"
            size: Look.icon.sm
            color: Theme.outline
        }
        Label {
            Layout.fillWidth: true
            role: "caption"
            color: Theme.outline
            text: "SET IN YOUR CONFIG"
        }
        Label {
            role: "caption"
            color: Theme.outline
            text: "plugins." + root.p.name + ".settings · from plugin.toml"
        }
    }
    Rectangle {
        visible: (root.p.settings ?? []).length > 0
        Layout.fillWidth: true
        implicitHeight: rows.implicitHeight
        radius: Look.radiusSmall
        color: "transparent"
        border.width: 1
        border.color: Theme.outlineVariant
        Column {
            id: rows
            width: parent.width
            Repeater {
                model: root.p.settings ?? []
                PluginSettingRow {
                    required property var modelData
                    width: rows.width
                    row: modelData
                    plugin: root.p.name
                }
            }
        }
    }

    RowLayout {
        visible: root.places() !== ""
        Layout.fillWidth: true
        spacing: Look.space.sm
        Icon {
            name: "place_item"
            size: Look.icon.sm
            color: Theme.outline
        }
        Label {
            Layout.fillWidth: true
            role: "caption"
            color: Theme.onSurfaceVariant
            elide: Text.ElideRight
            text: "PLACES  " + root.places()
        }
    }

    // Its own page (`[look] settings`), below the generated rows.
    Item {
        id: own
        visible: ownSlot.item !== null || ownSlot.failed
        Layout.fillWidth: true
        implicitHeight: ownSlot.item?.implicitHeight ?? (ownSlot.failed ? Look.control.md : 0)
        PluginSlot {
            id: ownSlot
            name: (root.p.slots ?? []).includes("settings") ? root.p.name : ""
            slot: "settings"
            host: own
        }
        Binding {
            target: ownSlot.item
            property: "width"
            value: own.width
            when: ownSlot.item !== null
        }
        Label {
            visible: ownSlot.failed
            role: "caption"
            color: Theme.error
            text: "Its Settings.qml failed: " + ownSlot.error
        }
    }
}
