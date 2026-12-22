pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../core"
import "../../../modules/plugins"
import ".."
import "../blocks"
import "../radios"

// Settings › Plugins (184): read-only, what the config turns on. A card per
// plugin: its glyph, name, kind and source, its slots and status; a card
// opens (a click; a failed one starts open) to what it runs, why it isn't
// running, since when, the log's last lines and the two actions, Restart
// and Open log. Without plugins a short note. While sharing, a private
// module's command and log lines hide.
//   info: state.plugins (default: live)
Item {
    id: root

    property var info: Plugins.info
    property var opened: ({})

    readonly property var list: info.list ?? []
    readonly property bool fill: list.length === 0

    implicitHeight: list.length > 0 ? column.implicitHeight : 0

    function failed(p: var): bool {
        return p.health === "stopped" || p.health === "incompatible";
    }
    function isOpen(p: var): bool {
        return opened[p.name] ?? failed(p);
    }
    function statusWord(p: var): string {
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
    function statusIcon(p: var): string {
        return p.health === "running" ? "check" : failed(p) ? (p.health === "stopped" ? "close" : "block") : p.health === "backing_off" ? "restart_alt" : "radio_button_unchecked";
    }
    // What it has: a program (and its mode), a look, or both.
    function kindWord(p: var): string {
        const prog = p.program ? "Program" + (p.program === "interval" ? "" : " (" + p.program + ")") : "";
        return prog && p.look ? prog + " and look" : prog || "Look";
    }
    function private_(p: var): bool {
        return Plugins.sharing && (info.modules?.[p.name]?.private ?? true);
    }
    function since(p: var): string {
        if (!p.since)
            return "";
        return Qt.formatTime(new Date(p.since * 1000), "hh:mm");
    }

    SettingsNotice {
        visible: root.list.length === 0
        anchors.fill: parent
        icon: "extension_off"
        title: "No plugins"
        text: "Command modules come from [[bar.custom]] in your config, placed with a custom:<name> bar entry; process plugins from [plugins.<name>] exec, placed with plugin:<name>."
    }

    ColumnLayout {
        id: column
        visible: root.list.length > 0
        width: parent.width
        spacing: Look.space.sm

        SectionLabel {
            Layout.fillWidth: true
            text: "Yours · " + root.list.length
        }

        Repeater {
            model: root.list

            Card {
                id: card
                required property var modelData
                readonly property var p: modelData
                readonly property bool open: root.isOpen(p)

                Layout.fillWidth: true
                level: "high"
                radius: Look.radiusNormal
                spacing: Look.space.md

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Look.space.md

                    Icon {
                        name: card.p.look ? "extension" : "terminal"
                        size: Look.icon.md
                        color: Theme.onSurfaceVariant
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        Label {
                            Layout.fillWidth: true
                            role: "bodyStrong"
                            elide: Text.ElideRight
                            text: card.p.name
                        }
                        Label {
                            Layout.fillWidth: true
                            role: "caption"
                            color: Theme.onSurfaceVariant
                            elide: Text.ElideMiddle
                            text: root.kindWord(card.p) + " · " + card.p.source
                        }
                    }
                    Repeater {
                        model: card.p.slots ?? []

                        Chip {
                            required property string modelData
                            kind: "outline"
                            text: modelData
                        }
                    }
                    Chip {
                        kind: root.failed(card.p) ? "outline" : "tonal"
                        icon: root.statusIcon(card.p)
                        text: root.statusWord(card.p)
                    }
                    IconButton {
                        icon: card.open ? "expand_less" : "expand_more"
                        accessibleName: card.open ? "Less" : "More"
                        onClicked: {
                            const o = Object.assign({}, root.opened);
                            o[card.p.name] = !card.open;
                            root.opened = o;
                        }
                    }
                }

                GridLayout {
                    visible: card.open
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: Look.space.lg
                    rowSpacing: Look.space.xs

                    Label {
                        role: "caption"
                        color: Theme.onSurfaceVariant
                        text: "Runs"
                    }
                    Label {
                        Layout.fillWidth: true
                        role: "body"
                        elide: Text.ElideRight
                        text: root.private_(card.p) ? "Hidden while sharing" : card.p.detail
                    }
                    Label {
                        visible: card.p.reason !== ""
                        role: "caption"
                        color: Theme.onSurfaceVariant
                        text: card.p.health === "running" ? "Note" : "Why"
                    }
                    Label {
                        visible: card.p.reason !== ""
                        Layout.fillWidth: true
                        role: "body"
                        color: root.failed(card.p) ? Theme.error : Theme.onSurface
                        wrapMode: Text.Wrap
                        text: root.private_(card.p) ? "Hidden while sharing" : card.p.reason + (card.p.retry_s ? " · next try in " + card.p.retry_s + " s (" + card.p.tries + "/" + card.p.max_tries + ")" : "")
                    }
                    Label {
                        visible: root.since(card.p) !== ""
                        role: "caption"
                        color: Theme.onSurfaceVariant
                        text: "Since"
                    }
                    Label {
                        visible: root.since(card.p) !== ""
                        role: "body"
                        text: root.since(card.p)
                    }
                }

                Rectangle {
                    visible: card.open && (card.p.tail ?? []).length > 0 && !root.private_(card.p)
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
                        text: (card.p.tail ?? []).join("\n")
                    }
                }

                RowLayout {
                    visible: card.open
                    Layout.fillWidth: true
                    spacing: Look.space.sm

                    Button {
                        kind: "tonal"
                        size: "sm"
                        icon: "restart_alt"
                        text: "Restart"
                        // A process plugin runs unplaced unless it is on demand (off).
                        enabled: card.p.placed || (card.p.program === "running" && card.p.health !== "off")
                        onClicked: Plugins.act("restart", card.p.name)
                    }
                    Button {
                        kind: "tonal"
                        size: "sm"
                        icon: "description"
                        text: "Open log"
                        onClicked: Plugins.act("log", card.p.name)
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                }
            }
        }

        Label {
            Layout.fillWidth: true
            Layout.topMargin: Look.space.sm
            role: "caption"
            color: Theme.outline
            wrapMode: Text.Wrap
            text: "Read-only: plugins come from your config. spectra plugin list shows the same."
        }
    }
}
