import Spectra.Design
import Spectra.Design.Minimal

// The bar's "connect" entry: minimal's devices glyph, on the status pill's
// ground and in its slot size when grouped.
//   cfg, popouts, monitor, grouped: from the bar's host
ConnectBarEntry {
    property var cfg: null
    property bool grouped: false

    ground: Look.surfaceColor(grouped ? "high" : Look.barLevel)
    box: grouped ? Look.barWsSlot : Look.barPillWidth
}
