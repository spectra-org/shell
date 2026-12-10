import QtQuick
import "../../../core"
import "../../../modules/welcome"
import ".."
import "../blocks"

// The keys step (KB2): only Spectra's globals Hyprland seems not to bind,
// each with its hl.bind line (the suggested key from docs/running.md) and
// Copy line; Copy all for every one. "Looks unbound", never "broken": a
// bind in a script or without its description can't be seen.
Column {
    id: root

    readonly property var keys: Welcome.info.keys ?? ({})
    readonly property var unbound: keys.unbound ?? []

    spacing: Look.space.md

    Label {
        width: parent.width
        role: "body"
        color: Theme.onSurfaceVariant
        wrapMode: Text.Wrap
        text: !root.keys.read ? "Hyprland's binds couldn't be read, so every key is listed. Add the lines you want to hyprland.lua." : root.unbound.length === 0 ? "Every one of Spectra's keys is bound in your Hyprland config." : root.unbound.length + " of Spectra's keys look unbound in your Hyprland config. Add the lines to hyprland.lua (or the Nix that writes it); the key is a suggestion."
    }
    Label {
        width: parent.width
        visible: (root.keys.opaque ?? 0) > 0
        role: "bodySmall"
        color: Theme.onSurfaceVariant
        wrapMode: Text.Wrap
        text: root.keys.opaque + " of your global binds have no description, so they can't be told apart: some keys here may be bound already. Binds with description = \"spectra:<name>\" are recognised."
    }

    StyledFlickable {
        width: parent.width
        height: Math.min(list.implicitHeight, 6 * Look.control.lg + 5 * Look.space.md)
        contentHeight: list.implicitHeight
        clip: true
        visible: root.unbound.length > 0

        Column {
            id: list
            width: parent.width
            spacing: Look.space.md

            Repeater {
                model: root.unbound

                Column {
                    id: key
                    required property var modelData
                    width: list.width
                    spacing: Look.space.xs

                    WelcomeRow {
                        icon: "keyboard"
                        title: key.modelData.label
                        sub: "spectra:" + key.modelData.name + (key.modelData.key ? "" : " · pick a key")

                        Button {
                            kind: "tonal"
                            size: "sm"
                            icon: "content_copy"
                            text: "Copy line"
                            onClicked: Welcome.copy(key.modelData.line)
                        }
                    }
                    WelcomeCode {
                        text: key.modelData.line
                    }
                }
            }
        }
    }

    Row {
        spacing: Look.space.md
        visible: root.unbound.length > 0

        Button {
            kind: "tonal"
            icon: "content_copy"
            text: "Copy all " + root.unbound.length
            onClicked: Welcome.copyAllKeys()
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            visible: (root.keys.bound ?? 0) > 0
            role: "bodySmall"
            color: Theme.onSurfaceVariant
            text: root.keys.bound + " bound already"
        }
    }
}
