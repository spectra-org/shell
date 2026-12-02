import QtQuick
import "../../core"
import "../../modules/bar"
import "blocks"

// The bar clock: the configured format (default hours over minutes),
// centred, fixed-width digits.
Label {
    required property var cfg

    horizontalAlignment: Text.AlignHCenter
    role: Look.barClockRole
    tabular: true
    lineHeight: Look.barClockLineHeight
    text: Qt.formatDateTime(Clock.date, cfg.format)
}
