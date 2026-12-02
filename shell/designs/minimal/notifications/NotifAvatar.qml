import QtQuick
import ".."
import Quickshell.Widgets
import "../../../core"
import "../../../modules/notifications"
import "../blocks"

// A notification's picture: its image or app icon, else a badge
// with the app's initial (critical: a warning glyph on onErrorContainer).
//   notification: the notification object (protocol `popups`/`history` entry)
//   size:         width and height (default Look.notifAvatarSize)
//   radius:       corners of the picture and the badge (default round;
//                 a critical badge is at most radiusSmall)
Item {
    id: root

    required property var notification
    property int size: Look.notifAvatarSize
    property real radius: Look.radiusFull

    readonly property bool _critical: notification.urgency === "critical"
    readonly property string _initial: (notification.app || notification.summary || "?").charAt(0).toUpperCase()

    implicitWidth: size
    implicitHeight: size

    Rectangle {
        anchors.fill: parent
        visible: !pic.visible
        radius: root._critical ? Math.min(root.radius, Look.radiusSmall) : root.radius
        color: root._critical ? Theme.onErrorContainer : Theme.primaryContainer

        Label {
            anchors.centerIn: parent
            visible: !root._critical
            role: root.size >= Look.control.sm ? "title" : "caption"
            color: Theme.onPrimaryContainer
            text: root._initial
        }
        Icon {
            anchors.centerIn: parent
            visible: root._critical
            name: "warning"
            size: root.size >= Look.control.md ? Look.icon.lg : Look.icon.sm
            filled: true
            color: Theme.errorContainer
        }
    }

    ClippingRectangle {
        id: pic
        anchors.fill: parent
        radius: root.radius
        color: "transparent"
        visible: img.source.toString() !== "" && img.status !== Image.Error

        Image {
            id: img
            anchors.fill: parent
            source: Notifications.imageSource(root.notification)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 2 * root.size
            sourceSize.height: 2 * root.size
        }
    }
}
