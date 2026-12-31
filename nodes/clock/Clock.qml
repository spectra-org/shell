import QtQuick
import Spectra
import Spectra.Design

// The bar clock: the configured format (default hours over minutes),
// centred, fixed-width digits. The time is the bar's (Spectra.now: to the
// minute, to the second while a bar format shows seconds).
//   cfg:     the bar's [bar.clock] (format)
//   popouts: the bar's popout state (unused)
Label {
    required property var cfg
    property var popouts: null

    horizontalAlignment: Text.AlignHCenter
    role: Look.barClockRole
    tabular: true
    lineHeight: Look.barClockLineHeight
    text: Qt.formatDateTime(Spectra.now, cfg.format)
}
