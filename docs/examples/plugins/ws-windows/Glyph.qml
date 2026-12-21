import QtQuick
import Spectra

// A Material Symbols glyph in the shell's icon font.
Text {
    property string name: ""
    property bool filled: false
    property int size: Spectra.look.icon.md

    text: Spectra.look.iconFamily !== "" ? name : ""
    color: Spectra.theme.onSurface
    font.family: Spectra.look.iconFamily
    font.pixelSize: size
    font.variableAxes: ({
            "FILL": filled ? 1 : 0,
            "wght": Spectra.look.iconWeight
        })
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    width: size
    height: size
}
