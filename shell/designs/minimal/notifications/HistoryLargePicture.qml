import QtQuick
import ".."
import Quickshell.Widgets
import "../../../modules/notifications"
import "../../../modules/notifications/cards.js" as Cards

// A notification's picture shown large: a screenshot, a photo
// someone sent. Only when the image is clearly not square (Cards.isPicture):
// a square one is taken for an avatar and stays the small round picture.
// Cropped to the card's width and `pictureHeight`.
//   notification:  the notification object
//   pictureHeight: its height when shown (HistorySizes.imageHeight)
//   shown:         (read) it is a large picture and loaded
Item {
    id: root

    required property var notification
    property int pictureHeight: HistorySizes.imageHeight
    readonly property bool shown: img.status === Image.Ready && Cards.isPicture(img.implicitWidth, img.implicitHeight)

    visible: shown
    implicitHeight: shown ? pictureHeight : 0

    ClippingRectangle {
        anchors.fill: parent
        radius: Look.radiusNormal
        color: "transparent"

        Image {
            id: img
            anchors.fill: parent
            source: (root.notification.image ?? "") !== "" ? Notifications.imageSource({
                image: root.notification.image
            }) : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 2 * Look.historyWidth
        }
    }
}
