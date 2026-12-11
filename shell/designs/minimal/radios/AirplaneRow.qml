import QtQuick
import QtQuick.Layouts
import ".."
import "../../../core"
import "../../../modules/radios"
import "../blocks"
import "glyphs.js" as G

// The shared airplane block on top of both radio popouts (177 RA2): one
// card, identical in both, that says what it turns off; tinted while on.
// Left out without rfkill.
//   available, on: shown instead of the live ones (gallery)
//   wifiOn, btOn:  the radios (one turned back on keeps airplane mode)
Rectangle {
    id: root

    property bool available: Radios.available
    property bool on: Radios.airplane
    property bool wifiOn: false
    property bool btOn: false

    visible: available
    implicitHeight: header.implicitHeight + 2 * Look.space.xs
    radius: Look.radiusSmall
    color: on ? Theme.primaryContainer : Theme.surfaceContainerHigh

    RadioHeader {
        id: header
        x: 0
        y: Look.space.xs
        width: parent.width - Look.space.xs
        icon: "flight"
        title: "Airplane mode"
        subtitle: G.airplaneNote(root.on, root.wifiOn, root.btOn)
        subtitleColor: root.on ? Theme.primary : Theme.onSurfaceVariant
        quiet: true
        checked: root.on
        onToggled: Radios.setAirplane(!root.on)
    }
}
