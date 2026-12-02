import QtQuick
import ".."
import Quickshell.Widgets
import "../../../core"
import "../../../modules/notifications"
import "../blocks"

// The round picture that leads an app group (Caelestia's): the
// newest entry's picture (an avatar, a screenshot, a cover, cropped round)
// with the app's icon as a small badge at the bottom right; without a
// picture the app's icon on a tonal disc (critical: a warning glyph on the
// error colour; low urgency: a quiet surface).
//   notification: the group's newest entry
//   critical:     the group has a critical entry
//   ring:         the colour round the badge (the group's background)
//   size:         the picture's edge (HistorySizes.picture)
Item {
    id: root

    required property var notification
    property bool critical: false
    property color ring: Theme.surface
    property int size: HistorySizes.picture

    readonly property string _picture: (notification.image ?? "") !== "" ? Notifications.imageSource({
        image: notification.image
    }) : ""
    readonly property bool _hasPicture: !critical && pic.status === Image.Ready

    implicitWidth: size
    implicitHeight: size

    // No picture: the app icon on a disc.
    Rectangle {
        anchors.fill: parent
        visible: !root._hasPicture
        radius: Look.radiusFull
        color: root.critical ? Theme.error : root.notification.urgency === "low" ? Look.surfaceColor("high") : Theme.primaryContainer

        Icon {
            anchors.centerIn: parent
            visible: root.critical
            name: "warning"
            size: Look.icon.lg
            filled: true
            color: Theme.onError
        }
        HistoryAppIcon {
            anchors.centerIn: parent
            visible: !root.critical
            notification: root.notification
            size: Look.icon.lg
        }
    }

    ClippingRectangle {
        anchors.fill: parent
        visible: root._hasPicture
        radius: Look.radiusFull
        color: "transparent"

        Image {
            id: pic
            anchors.fill: parent
            source: root._picture
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 2 * root.size
            sourceSize.height: 2 * root.size
        }
    }

    // The app badge, only over a picture.
    Rectangle {
        visible: root._hasPicture
        x: root.size - width + Look.stroke.ringGap
        y: root.size - height + Look.stroke.ringGap
        width: HistorySizes.badge + 2 * Look.stroke.ring
        height: width
        radius: Look.radiusFull
        color: root.ring

        Rectangle {
            anchors.centerIn: parent
            width: HistorySizes.badge
            height: width
            radius: Look.radiusFull
            color: Theme.primaryContainer

            HistoryAppIcon {
                anchors.centerIn: parent
                notification: root.notification
                size: Look.icon.sm - Look.space.xs
            }
        }
    }
}
