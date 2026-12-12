pragma ComponentBehavior: Bound

import QtQuick
import "../../../../core"
import "../.."
import "../../blocks"
import "../../accounts"

// One account as a compact card (178 AC2): the avatar with its state dot,
// the name and kind · server, the fix for a problem and ⋮ (the other
// actions, a row under the card); the state line; "Also used by" for a
// shared account's owner; the account's own switches; the sign-out
// confirm listing what each app loses.
//   card: an AppAccounts.cards() entry; more, confirming: (the page's)
//   act(id), fix(), toggleMore(), switched(id, on), confirmed(), cancelled()
Surface {
    id: root

    property var card: ({})
    property bool more: false
    property bool confirming: false
    readonly property var line: card.line ?? {}
    readonly property color tone: line.tone === "error" ? Theme.error : line.tone === "warn" ? Theme.yellow : line.tone === "primary" ? Theme.primary : card.account?.enabled === false || card.account?.status === "offline" ? Theme.outline : Theme.green
    readonly property real indent: avatar.width + Look.space.md

    signal act(string id)
    signal fix
    signal toggleMore
    signal switched(string id, bool on)
    signal confirmed
    signal cancelled

    level: "high"
    radius: Look.radiusNormal
    implicitHeight: col.implicitHeight + 2 * Look.space.md

    Column {
        id: col
        x: Look.space.md
        y: Look.space.md
        width: parent.width - 2 * Look.space.md
        spacing: Look.space.sm

        Item {
            width: parent.width
            height: Look.control.md

            AccountAvatar {
                id: avatar
                anchors.verticalCenter: parent.verticalCenter
                account: root.card.account ?? null
                icon: root.card.icon ?? "account_circle"
                tertiary: root.card.tertiary ?? false
            }
            Column {
                anchors.left: avatar.right
                anchors.leftMargin: Look.space.md
                anchors.right: buttons.left
                anchors.rightMargin: Look.space.sm
                anchors.verticalCenter: parent.verticalCenter

                Label {
                    width: parent.width
                    role: "bodyStrong"
                    elide: Text.ElideRight
                    text: root.card.title ?? ""
                }
                Label {
                    width: parent.width
                    role: "caption"
                    color: Theme.onSurfaceVariant
                    elide: Text.ElideRight
                    text: root.card.sub ?? ""
                }
            }
            Row {
                id: buttons
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Look.space.xs

                Button {
                    visible: (root.card.fix ?? "") !== ""
                    size: "sm"
                    icon: "login"
                    text: root.card.fix ?? ""
                    onClicked: root.fix()
                }
                IconButton {
                    visible: (root.card.actions ?? []).length > 0
                    kind: root.more ? "tonal" : "plain"
                    size: "sm"
                    icon: "more_vert"
                    accessibleName: "More for this account"
                    onClicked: root.toggleMore()
                }
            }
        }

        Row {
            x: root.indent
            width: parent.width - x
            spacing: Look.space.sm

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: root.line.icon || (root.line.tone === "error" ? "error" : "check_circle")
                size: Look.icon.sm
                filled: true
                color: root.tone
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                role: "caption"
                color: root.line.tone === "" ? Theme.onSurfaceVariant : root.tone
                text: root.line.text ?? ""
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                visible: text !== ""
                role: "caption"
                color: Theme.outline
                text: root.card.meta ? "· " + root.card.meta : ""
            }
        }

        Flow {
            visible: (root.card.uses ?? []).length > 0
            x: root.indent
            width: parent.width - x
            spacing: Look.space.sm

            Label {
                height: Look.control.sm
                verticalAlignment: Text.AlignVCenter
                role: "caption"
                color: Theme.outline
                text: "Also used by"
            }
            Repeater {
                model: root.card.uses ?? []

                Chip {
                    required property var modelData
                    kind: "surface"
                    icon: modelData.icon
                    text: modelData.text
                }
            }
        }

        Repeater {
            model: root.card.switches ?? []

            AccountSwitch {
                required property var modelData
                x: root.indent
                width: col.width - x
                text: modelData.text
                hint: modelData.hint
                checked: modelData.checked
                onToggled: root.switched(modelData.id, !checked)
            }
        }

        Flow {
            visible: root.more && !root.confirming
            x: root.indent
            width: parent.width - x
            spacing: Look.space.sm

            Repeater {
                model: root.more ? root.card.actions ?? [] : []

                Button {
                    required property var modelData
                    kind: "tonal"
                    size: "sm"
                    icon: modelData.icon
                    text: modelData.text
                    onClicked: root.act(modelData.id)
                }
            }
        }

        // Signing the owner's account out: what every app loses.
        Column {
            visible: root.confirming
            x: root.indent
            width: parent.width - x
            spacing: Look.space.sm

            Label {
                width: parent.width
                role: "bodyStrong"
                text: root.card.confirmTitle ?? ""
            }
            Label {
                width: parent.width
                role: "caption"
                color: Theme.onSurfaceVariant
                wrapMode: Text.Wrap
                text: "This is the one sign-in your apps share; signing out here stops all of them:"
            }
            Repeater {
                model: root.confirming ? root.card.losses ?? [] : []

                Row {
                    required property var modelData
                    width: root.width - root.indent - 2 * Look.space.md
                    spacing: Look.space.sm

                    Icon {
                        name: modelData.icon
                        size: Look.icon.sm
                        color: Theme.onSurfaceVariant
                    }
                    Label {
                        width: parent.width - Look.icon.sm - Look.space.sm
                        role: "caption"
                        wrapMode: Text.Wrap
                        text: modelData.title + ": " + modelData.text
                    }
                }
            }
            Row {
                spacing: Look.space.sm

                Button {
                    kind: "tonal"
                    size: "sm"
                    text: "Cancel"
                    onClicked: root.cancelled()
                }
                Button {
                    size: "sm"
                    icon: "logout"
                    text: "Sign out everywhere"
                    onClicked: root.confirmed()
                }
            }
        }
    }
}
