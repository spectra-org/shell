import QtQuick
import Quickshell
import ".."
import "../../../core"
import "../../../modules/launcher"
import "../blocks"

// One launcher result (051, 095): an app (icon, name, description, a heart
// on favourites), a command (a glyph tile, its live state at the end; a
// guarded one ends in a timer and, while counting down (LP3), turns
// errorContainer with "Shut down in 4 s" and a draining bar), the
// calculator's result (Enter copies). The selection is the list's sliding
// highlight; ListRow adds the hover layer. (Wallpapers are the picker's
// strip, not rows.)
//   row:        the result (no `kind`: an app)
//   filledPick: selected in the filled look (content on secondaryContainer)
//   favourite:  the app has a heart
//   pending, leftS, fraction: this row counts down, seconds left, 1 → 0
// A plugin's command (185) ends in a chip with the plugin's name (and its
// state when on); a pick list's row ("pick") is a glyph tile, a check when
// it is the current choice.
ListRow {
    id: root

    property var row: null
    property bool filledPick: false
    property bool favourite: false
    property bool pending: false
    property int leftS: 0
    property real fraction: 0

    readonly property string kind: row?.kind ?? "app"
    readonly property var cmd: row?.cmd ?? null
    readonly property bool guarded: cmd?.guarded === true
    readonly property string plugin: cmd?.plugin ?? ""
    readonly property string state: kind !== "command" ? "" : plugin !== "" ? ({
            on: "On",
            busy: "…"
        })[cmd.state] ?? "" : LauncherCommands.state(cmd?.id ?? "")
    readonly property color fgMain: pending ? Theme.onErrorContainer : (filledPick ? Theme.onSecondaryContainer : Theme.onSurface)
    readonly property color fgSub: pending ? Theme.onErrorContainer : (filledPick ? Theme.onSecondaryContainer : Theme.outline)

    radius: Look.launcherRowRadius
    Accessible.name: row?.name ?? ""

    // The countdown: the row turns errorContainer, a bar drains.
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: Theme.errorContainer
        visible: root.pending
    }
    Rectangle {
        visible: root.pending
        x: root.radius
        anchors.bottom: parent.bottom
        width: (parent.width - 2 * root.radius) * root.fraction
        height: Look.launcherCountdownBar
        radius: height / 2
        color: Theme.error
    }

    Item {
        id: lead
        x: Look.space.md
        anchors.verticalCenter: parent.verticalCenter
        width: Look.launcherIconSize
        height: Look.launcherIconSize

        // App icon (or a quiet symbol without one).
        Image {
            id: icon
            visible: root.kind === "app"
            anchors.fill: parent
            source: root.kind === "app" ? root.iconSource(root.row) : ""
            asynchronous: true
            sourceSize.width: 2 * Look.launcherIconSize
            sourceSize.height: 2 * Look.launcherIconSize
        }
        Icon {
            anchors.centerIn: parent
            visible: root.kind === "app" && icon.status !== Image.Ready
            name: "apps"
            size: Look.icon.xl
            color: Theme.onSurfaceVariant
        }

        // A glyph tile: commands, the calculator.
        Rectangle {
            visible: root.kind === "command" || root.kind === "calc" || root.kind === "pick"
            anchors.fill: parent
            radius: Look.radiusSmall
            color: root.pending ? Theme.error : root.kind === "calc" ? Theme.primary : root.guarded ? Theme.errorContainer : Theme.secondaryContainer

            Icon {
                anchors.centerIn: parent
                name: root.kind === "calc" ? "calculate" : (root.row?.icon || "terminal")
                size: Look.icon.lg
                color: root.pending ? Theme.onError : root.kind === "calc" ? Theme.onPrimary : root.guarded ? Theme.onErrorContainer : Theme.onSecondaryContainer
            }
        }
    }

    Column {
        x: lead.x + lead.width + Look.space.md
        anchors.verticalCenter: parent.verticalCenter
        width: trail.x - Look.space.md - x

        Label {
            width: parent.width
            role: "title"
            color: root.fgMain
            elide: Text.ElideRight
            text: root.pending ? root.cmd.name + " in " + root.leftS + " s" : (root.row?.name ?? "")
        }
        Label {
            width: parent.width
            role: "bodySmall"
            color: root.fgSub
            elide: Text.ElideRight
            visible: text !== ""
            text: root.description()
        }
    }

    // The end: a heart, a state, the monitors, a copy or timer hint.
    Row {
        id: trail
        x: parent.width - width - Look.space.md
        anchors.verticalCenter: parent.verticalCenter
        spacing: Look.space.xs

        Icon {
            visible: root.kind === "app" && root.favourite
            anchors.verticalCenter: parent.verticalCenter
            name: "favorite"
            filled: true
            size: Look.launcherHeartSize
            color: Theme.primary
        }
        Icon {
            visible: root.kind === "pick" && root.row?.checked === true
            anchors.verticalCenter: parent.verticalCenter
            name: "check"
            size: Look.icon.md
            color: Theme.primary
        }
        Chip {
            visible: root.plugin !== ""
            anchors.verticalCenter: parent.verticalCenter
            kind: "outline"
            icon: "extension"
            text: root.plugin
        }
        Chip {
            visible: root.state !== ""
            anchors.verticalCenter: parent.verticalCenter
            kind: root.state === "On" ? "accent" : "surface"
            text: root.state
        }
        Icon {
            visible: (root.guarded && !root.pending) || (root.kind === "calc" && root.row?.value !== null)
            anchors.verticalCenter: parent.verticalCenter
            name: root.kind === "calc" ? "content_copy" : "timer"
            filled: false
            size: Look.icon.md
            color: root.fgSub
        }
    }

    function description(): string {
        if (pending)
            return "Esc cancels · Enter runs it now";
        if (kind === "app")
            return row?.comment || row?.genericName || "";
        return row?.description ?? "";
    }

    function iconSource(entry: var): string {
        const icon = entry?.icon ?? "";
        if (icon.startsWith("/"))
            return "file://" + icon;
        if (icon.startsWith("data:") || icon.startsWith("file:"))
            return icon;
        return icon === "" ? "" : AppIcons.source(icon);
    }
}
