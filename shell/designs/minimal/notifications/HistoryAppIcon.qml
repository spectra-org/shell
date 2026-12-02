import QtQuick
import ".."
import Quickshell.Widgets
import "../../../modules/notifications"

// The icon of a history group: the app's icon from its desktop
// file, or for a browser split per website the site's picture; without one
// the app's initial in a badge.
//   notification: the group's newest entry
//   site:         the website's image path ("" = an app group)
//   size:         width and height
Item {
    id: root

    required property var notification
    property string site: ""
    property int size: HistorySizes.groupIcon

    readonly property string _icon: site !== "" ? Notifications.imageSource({
        image: site
    }) : Notifications.appIcon(notification)

    implicitWidth: size
    implicitHeight: size

    NotifAvatar {
        anchors.fill: parent
        visible: !pic.visible
        // The app's initial (never the sender's picture or the critical glyph).
        notification: ({
                app: root.notification.app,
                summary: root.notification.summary,
                urgency: "normal",
                image: "",
                icon: ""
            })
        size: root.size
    }
    ClippingRectangle {
        id: pic
        anchors.fill: parent
        radius: root.site !== "" ? Look.radiusSmall : 0
        color: "transparent"
        visible: img.source.toString() !== "" && img.status !== Image.Error

        Image {
            id: img
            anchors.fill: parent
            source: root._icon
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            sourceSize.width: 2 * root.size
            sourceSize.height: 2 * root.size
        }
    }
}
