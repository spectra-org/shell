import QtQuick
import QtQuick.Layouts
import ".."
import "../../../core"
import "../../../contracts" as Contracts
import "../../../modules/radios"
import "../blocks"
import "glyphs.js" as G

// The shared airplane block on top of both radio popouts (177 RA2): one
// card, identical in both, that says what it turns off; tinted while on.
// Left out without rfkill.
//   available, on: shown instead of radios@1's (gallery)
//   wifiOn, btOn:  the radios (one turned back on keeps airplane mode)
Rectangle {
    id: root

    property bool available: radios.state.rfkill ?? false
    property bool on: radios.state.airplane ?? false
    property bool wifiOn: false
    property bool btOn: false

    visible: available
    implicitHeight: header.implicitHeight + 2 * Look.space.xs
    radius: Look.radiusSmall
    color: on ? Theme.primaryContainer : Theme.surfaceContainerHigh

    Contracts.Radios {
        id: radios
    }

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
