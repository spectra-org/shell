pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import "../../../modules/sharing"
import ".."
import "../blocks"

// The share card's "Hidden from this share" (PV1): a row per item with a
// switch (on = hidden), for this share only. Show all · Hide all below,
// Back to config once anything changed. The hold: a note, switches off.
// Keys (pinned card): 1-6 flip the nth live item, A shows all, H hides
// all, R goes back to config (key()).
//   privacy: state.share_privacy (default: live)
//   keys:    opened from the sharePrivacy key: numbers and key hints
//   send(op, items, source): changes it (default: Sharing.privacyOverride)
Column {
    id: root

    property var privacy: Sharing.privacy
    property bool keys: false
    property var send: (op, items, source) => Sharing.privacyOverride(op, items, source)

    readonly property var items: privacy?.items ?? []
    readonly property bool held: privacy?.held ?? false
    readonly property bool changed: privacy?.changed ?? false
    readonly property int hiddenCount: held ? items.length : items.filter(i => i.hidden).length
    readonly property bool windowShare: items.some(i => i.source === "window")

    function toggle(i: int, source: string): void {
        const it = root.items[i];
        if (!it || !it.live || root.held)
            return;
        root.send(it.hidden ? "show" : "hide", [it.name], source);
    }
    function all(op: string, source: string): void {
        if (!root.held)
            root.send(op, op === "reset" ? [] : ["all"], source);
    }
    // A key on the pinned card; true when it was one of ours.
    function key(e: var): bool {
        if (e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
            return false;
        if (e.key >= Qt.Key_1 && e.key <= Qt.Key_9)
            root.toggle(e.key - Qt.Key_1, "key");
        else if (e.key === Qt.Key_A)
            root.all("show", "key");
        else if (e.key === Qt.Key_H)
            root.all("hide", "key");
        else if (e.key === Qt.Key_R)
            root.all("reset", "key");
        else
            return false;
        return true;
    }

    visible: items.length > 0
    spacing: Look.space.sm

    Rectangle {
        visible: root.held
        width: root.width
        height: Look.control.sm
        radius: Look.radiusSmall
        color: Theme.errorContainer

        Row {
            anchors.verticalCenter: parent.verticalCenter
            x: Look.space.md
            spacing: Look.space.sm

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "hourglass_top"
                size: Look.icon.sm
                color: Theme.error
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                role: "bodySmall"
                color: Theme.onErrorContainer
                text: "Starting: everything stays hidden"
            }
        }
    }

    Item {
        width: root.width
        height: Look.icon.md

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: Look.space.sm

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "visibility_off"
                size: Look.icon.sm
                color: Theme.onSurfaceVariant
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                role: "label"
                color: Theme.onSurfaceVariant
                text: "Hidden from this share"
            }
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            role: "caption"
            color: Theme.outline
            text: root.hiddenCount + " of " + root.items.length
        }
    }

    Repeater {
        model: root.items

        SharingPrivacyRow {
            required property var modelData
            required property int index

            width: root.width
            item: modelData
            position: index
            keys: root.keys
            disabled: root.held
            onToggled: root.toggle(index, "card")
        }
    }

    Label {
        visible: root.windowShare
        width: root.width
        role: "bodySmall"
        color: Theme.onSurfaceVariant
        wrapMode: Text.WordWrap
        text: "Popups and widgets are not part of a window share."
    }

    Row {
        visible: !root.held
        spacing: Look.space.sm

        Button {
            kind: "tonal"
            size: "sm"
            text: "Show all"
            onClicked: root.all("show", "card")
        }
        Button {
            kind: "tonal"
            size: "sm"
            text: "Hide all"
            onClicked: root.all("hide", "card")
        }
    }
    Button {
        visible: root.changed && !root.held
        width: root.width
        size: "sm"
        icon: "undo"
        text: "Back to config"
        onClicked: root.all("reset", "card")
    }

    // The keys, when opened from the key.
    Flow {
        visible: root.keys
        width: root.width
        spacing: Look.space.sm

        Repeater {
            model: [["1-" + Math.min(9, root.items.length), "toggle"], ["A", "show all"], ["H", "hide all"], ["R", "config"], ["Esc", "close"]]

            Row {
                id: hint
                required property var modelData
                spacing: Look.space.xs

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(Look.icon.md, cap.implicitWidth + Look.space.sm)
                    height: Look.icon.md
                    radius: Look.radiusSmall / 2
                    color: Look.surfaceColor("highest")

                    Label {
                        id: cap
                        anchors.centerIn: parent
                        role: "caption"
                        color: Theme.onSurfaceVariant
                        text: hint.modelData[0]
                    }
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    role: "caption"
                    color: Theme.outline
                    text: hint.modelData[1]
                }
            }
        }
    }
}
