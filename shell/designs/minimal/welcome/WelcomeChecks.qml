import QtQuick
import "../../../core"
import "../../../modules/welcome"
import ".."
import "../blocks"

// The checks step (CK1): read-only rows, a chip per outcome and, for a
// problem, its fix line to copy (never run). Your own [[welcome.extra]]
// checks come last.
Column {
    id: root

    readonly property var checks: Welcome.info.checks ?? []

    spacing: Look.space.md

    function glyph(id: string): string {
        if (id.startsWith("extra:"))
            return "rule";
        return ({
                notifications: "notifications",
                polkit: "admin_panel_settings",
                secrets: "key",
                keyring: "lock_open",
                portal: "folder_open",
                "portal-hyprland": "screen_share",
                session: "play_circle"
            })[id] ?? "check";
    }
    function word(status: string): string {
        return ({
                ok: "OK",
                warn: "Note",
                fail: "Problem",
                pending: "…"
            })[status] ?? status;
    }

    StyledFlickable {
        width: parent.width
        height: Math.min(list.implicitHeight, 7 * Look.control.lg + 6 * Look.space.md)
        contentHeight: list.implicitHeight
        clip: true

        Column {
            id: list
            width: parent.width
            spacing: Look.space.md

            Repeater {
                model: root.checks

                Column {
                    id: check
                    required property var modelData
                    readonly property string status: modelData.status ?? "pending"
                    width: list.width
                    spacing: Look.space.xs

                    WelcomeRow {
                        icon: root.glyph(check.modelData.id)
                        tone: check.status
                        title: check.modelData.label
                        sub: check.modelData.detail ?? ""

                        Chip {
                            kind: check.status === "ok" ? "tonal" : check.status === "pending" ? "outline" : "accent"
                            icon: check.status === "ok" ? "check" : check.status === "pending" ? "" : "warning"
                            text: root.word(check.status)
                        }
                    }
                    Row {
                        x: Look.control.md + Look.space.md
                        width: parent.width - x
                        spacing: Look.space.sm
                        visible: (check.modelData.fix ?? "") !== ""

                        WelcomeCode {
                            width: parent.width - copy.width - parent.spacing
                            text: check.modelData.fix ?? ""
                        }
                        IconButton {
                            id: copy
                            kind: "plain"
                            size: "sm"
                            icon: "content_copy"
                            accessibleName: "Copy the fix line"
                            onClicked: Welcome.copy(check.modelData.fix ?? "")
                        }
                    }
                    Label {
                        x: Look.control.md + Look.space.md
                        visible: (check.modelData.help ?? "") !== ""
                        role: "bodySmall"
                        color: Theme.primary
                        text: check.modelData.help ?? ""
                    }
                }
            }
        }
    }

    Button {
        kind: "tonal"
        size: "sm"
        icon: "refresh"
        text: Welcome.info.checking ? "Checking…" : "Check again"
        onClicked: Welcome.recheck()
    }
}
