import QtQuick
import Spectra.Contracts
import Spectra.Design
import Spectra.Design.Minimal

// The bar's `sharing` entry: minimal's share chip where the layout puts it,
// its dot from privacy@1 (yellow while something is shown). Empty (no
// layout space) unless the bar shows the chip here.
//   cfg:     [bar.sharing] (unused)
//   popouts: the bar's popout state (the chip's card)
//   host:    the bar: the chip shows here when shareAt is "sharing"
//   fakes:   {contract: scenario} instead of the live state (gallery)
Item {
    id: root

    required property var cfg
    property var popouts: null
    property var host: null
    property var fakes: null

    readonly property bool empty: host?.shareAt !== "sharing"

    implicitWidth: chip.implicitWidth
    implicitHeight: chip.implicitHeight

    Privacy {
        id: privacy
        fake: root.fakes?.["privacy@1"] ?? ""
    }

    SharingChip {
        id: chip
        anchors.fill: parent
        popouts: root.popouts
        shown: privacy.state.shown
        pulse: root.fakes === null
    }
}
