import QtQuick
import Quickshell.Wayland
import "../../modules/weather"
import "weather"

// Weather widget, one window per screen (DesktopWidget): the
// card (WeatherWidgetContent). Moves to a free spot when covered.
DesktopWidget {
    id: widget

    readonly property var conf: Weather.info.widget ?? ({})

    group: "weather"
    homeSpot: conf.position ?? "top-right"
    cardWidth: WeatherLook.cardWidth(conf.size ?? 360)
    follow: conf.follow ?? "covered"
    candidates: (conf.follow_monitors ?? []).length > 0 ? (conf.follow_targets ?? []) : []
    card: box
    WlrLayershell.namespace: "spectra-weather-widget"

    WeatherWidgetContent {
        id: box
        width: widget.cardWidth
    }
}
