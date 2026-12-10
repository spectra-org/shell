pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import "../../../modules/polkit/flow.js" as Flow
import "../blocks"
import ".."

// Who authenticates: one identity as an avatar with name and user, or
// several (auth_admin's admins) as radio rows; picking one restarts PAM
// for that user.
//   identities, selected; chose(identity)
Column {
    id: root

    property var identities: []
    property var selected: null

    signal chose(var identity)

    readonly property int count: identities?.length ?? 0

    width: parent?.width ?? 0
    spacing: Look.space.xs

    component Who: Item {
        id: who
        property var identity: null
        property bool other: false
        width: parent?.width ?? 0
        height: PolkitLook.avatar

        PolkitAvatar {
            id: av
            anchors.verticalCenter: parent.verticalCenter
            name: Flow.displayName(who.identity)
            tertiary: who.other
        }
        Column {
            anchors.left: av.right
            anchors.leftMargin: Look.space.md
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter

            Label {
                width: parent.width
                role: "bodyStrong"
                elide: Text.ElideRight
                text: Flow.displayName(who.identity)
            }
            Label {
                width: parent.width
                role: "label"
                color: Theme.outline
                elide: Text.ElideRight
                text: (who.identity?.isGroup ? "group " : "") + (who.identity?.string ?? "")
            }
        }
    }

    Who {
        visible: root.count === 1
        identity: root.selected
    }

    Repeater {
        model: root.count > 1 ? root.identities : []

        ListRow {
            id: row
            required property var modelData
            required property int index
            width: root.width
            height: PolkitLook.row
            radius: Look.radiusNormal
            selected: Flow.same(root.selected, modelData)
            Accessible.name: Flow.displayName(modelData)
            onClicked: root.chose(modelData)

            Rectangle {
                id: dot
                x: Look.space.md
                anchors.verticalCenter: parent.verticalCenter
                width: PolkitLook.radio
                height: width
                radius: width / 2
                color: "transparent"
                border.width: row.selected ? Look.space.xs + 1 : Look.stroke.ring
                border.color: row.selected ? Theme.primary : Theme.outline
                Behavior on border.width {
                    SmallAnim {}
                }
            }
            Who {
                anchors.left: dot.right
                anchors.leftMargin: Look.space.md
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                identity: row.modelData
                other: row.index > 0
            }
        }
    }
}
