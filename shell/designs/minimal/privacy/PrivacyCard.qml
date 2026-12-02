pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import "../../../modules/privacy"
import "../../../modules/sharing"
import "../../../modules/sharing/scope.js" as S
import ".."
import "../blocks"

// The privacy entry's card (049 PC2, its hover, in BarPopout): a "Privacy"
// title; during a share a row that opens the share card; the microphone
// with its status, the allow switch (off mutes every input) and the apps
// recording; a note when an app unmuted a source during the block (muted
// again); the camera with its status and apps (no block yet).
//   share:      a share shows in this bar's entry
//   popouts:    the bar's BarPopoutState (the share row pins the share card)
//   micApps, micAppIds, micBlocked, reMuted, cameraApps: shown instead of
//               the live ones (default: live)
//   toggleMic:  the switch's action (default: Privacy.toggleMic)
Column {
    id: root

    property bool share: false
    property var popouts: null
    property var micApps: Privacy.micApps
    property var micAppIds: Privacy.micAppIds
    property bool micBlocked: Privacy.micBlocked
    property int reMuted: Privacy.reMuted
    property var cameraApps: Privacy.cameraApps
    property var toggleMic: () => Privacy.toggleMic()

    readonly property bool micUsed: (micApps ?? []).length > 0
    readonly property bool cameraUsed: (cameraApps ?? []).length > 0
    readonly property var shareLine: S.lines(Sharing.share)[0] ?? null

    // BarPopoutBody fits the popout to this.
    readonly property real naturalWidth: Look.privacyCardWidth

    width: naturalWidth
    spacing: Look.space.sm

    Row {
        height: Look.control.sm
        spacing: Look.space.sm

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "shield_person"
            filled: true
            size: Look.icon.md
            color: Theme.onSurfaceVariant
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            role: "title"
            text: "Privacy"
        }
    }

    ListRow {
        visible: root.share
        width: root.width
        height: Look.control.md
        radius: Look.radiusSmall
        Accessible.name: "Open the share card"
        onClicked: {
            if (root.popouts !== null)
                root.popouts.pin("sharing", "sharing", null, root.popouts.anchorY);
        }

        Rectangle {
            anchors.fill: parent
            z: -1
            radius: Look.radiusSmall
            color: Look.surfaceColor("high")
        }
        Icon {
            id: shareIcon
            x: Look.space.md
            anchors.verticalCenter: parent.verticalCenter
            name: "screen_share"
            filled: true
            size: Look.icon.md
            color: Theme.error
        }
        Label {
            anchors.left: shareIcon.right
            anchors.leftMargin: Look.space.md
            anchors.verticalCenter: parent.verticalCenter
            text: root.shareLine ? "Sharing " + root.shareLine.text : "Sharing the screen"
        }
        Icon {
            anchors.right: parent.right
            anchors.rightMargin: Look.space.sm
            anchors.verticalCenter: parent.verticalCenter
            name: "chevron_right"
            size: Look.icon.md
            color: Theme.onSurfaceVariant
        }
    }

    PrivacySection {
        width: root.width
        glyph: root.micBlocked ? "mic_off" : "mic"
        title: "Microphone"
        status: root.micBlocked ? "blocked" : root.micUsed ? "used" : "idle"
        switchable: true
        allowed: !root.micBlocked
        onToggled: root.toggleMic()
    }
    Repeater {
        model: root.micApps
        PrivacyAppRow {
            required property string modelData
            width: root.width
            name: modelData
            appId: root.micAppIds?.[modelData] ?? ""
            glyph: "mic"
            note: root.micBlocked ? "hears silence" : "recording"
        }
    }
    Label {
        visible: root.micBlocked && !root.micUsed
        width: root.width
        wrapMode: Text.WordWrap
        role: "bodySmall"
        color: Theme.onSurfaceVariant
        text: "Every input is muted."
    }
    Row {
        visible: root.micBlocked && root.reMuted > 0
        width: root.width
        spacing: Look.space.sm

        Icon {
            name: "warning"
            filled: true
            size: Look.icon.sm
            color: Theme.error
        }
        Label {
            width: root.width - Look.icon.sm - Look.space.sm
            wrapMode: Text.WordWrap
            role: "bodySmall"
            color: Theme.error
            text: "An app unmuted the microphone; muted again."
        }
    }

    Rectangle {
        width: root.width
        height: Look.stroke.hairline
        color: Theme.outlineVariant
    }

    PrivacySection {
        width: root.width
        glyph: "videocam"
        title: "Camera"
        status: root.cameraUsed ? "used" : "idle"
    }
    Repeater {
        model: root.cameraApps
        PrivacyAppRow {
            required property string modelData
            width: root.width
            name: modelData
            glyph: "videocam"
            note: "camera open"
        }
    }
    Label {
        width: root.width
        wrapMode: Text.WordWrap
        role: "bodySmall"
        color: Theme.onSurfaceVariant
        text: "Spectra can't block the camera yet."
    }
}
