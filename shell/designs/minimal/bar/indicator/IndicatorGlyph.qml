import QtQuick
import "../../../../core"
import "../../blocks"
import "../.."

// The output look: the glyph.
//   indicator: the BarIndicator it draws
Icon {
    required property var indicator

    name: indicator.it.icon
    size: Look.barIconSize
    filled: indicator.fill
    color: indicator.tint
}
