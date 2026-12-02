import QtQuick
import "../../../core"
import ".."

// The share frame itself: an error-red line Look.sharingFrame wide,
// its corners as round as the bar's fillets. SharingFrame is the window.
Rectangle {
    color: "transparent"
    radius: Look.barFillet
    border.width: Look.sharingFrame
    border.color: Theme.error
}
