pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import "../../../modules/sharing"
import "../../../modules/sharing/scope.js" as S
import ".."
import "../blocks"

// The share card (the chip's hover), inside BarPopout: a "Sharing" title, a row
// per shared monitor, region, workspace and window (from Hyprland's screencast
// events; never a title, 009; which app shares is not known), a note that
// stopping is the sharing app's job (Spectra can't), then what this share
// hides (SharingPrivacy). Pinned it takes the keyboard (SharingPrivacy.key;
// Tab and Space work on the switches; Esc is the popout's).
//   share:   what is shared, state.sharing (default: live)
//   privacy: state.share_privacy (default: live)
//   pinned:  pinned: the keyboard and a close button
//   keys:    opened from the sharePrivacy key: the key hints
//   send:    as SharingPrivacy's (the gallery's fake)
//   closeRequested(): the close button
Column {
    id: root

    property var share: Sharing.share
    property var privacy: Sharing.privacy
    property bool pinned: false
    property bool keys: false
    property var send: (op, items, source) => Sharing.privacyOverride(op, items, source)
    readonly property var rows: S.lines(share)

    signal closeRequested

    // BarPopoutBody fits the popout to this.
    readonly property real naturalWidth: Look.sharingCardWidth

    width: naturalWidth
    spacing: Look.space.sm

    onPinnedChanged: {
        if (pinned)
            forceActiveFocus();
    }
    Component.onCompleted: {
        if (pinned)
            forceActiveFocus();
    }
    Keys.onPressed: e => {
        if (root.pinned && privacyList.key(e))
            e.accepted = true;
    }

    Item {
        width: root.width
        height: Look.control.sm

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: Look.space.sm

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "screen_share"
                filled: true
                size: Look.icon.md
                color: Theme.error
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                role: "title"
                text: "Sharing"
            }
        }
        IconButton {
            visible: root.pinned
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            kind: "plain"
            size: "sm"
            icon: "close"
            accessibleName: "Close"
            onClicked: root.closeRequested()
        }
    }

    Repeater {
        model: root.rows

        Rectangle {
            id: row
            required property var modelData

            width: root.width
            height: Look.control.md
            radius: Look.radiusSmall
            color: Look.surfaceColor("high")

            Row {
                anchors.verticalCenter: parent.verticalCenter
                x: Look.space.md
                spacing: Look.space.md

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: row.modelData.icon
                    size: Look.icon.sm
                    color: Theme.onSurfaceVariant
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.text
                }
            }
        }
    }

    Label {
        width: root.width
        role: "bodySmall"
        color: Theme.onSurfaceVariant
        wrapMode: Text.WordWrap
        text: root.rows.length === 0 ? "Sharing mode is on. Widgets show less." : "Stop it in the app that shares. Widgets show less while sharing."
    }

    SharingPrivacy {
        id: privacyList
        width: root.width
        privacy: root.privacy
        keys: root.keys
        send: root.send
    }
}
