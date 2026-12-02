import QtQuick
import Quickshell.Wayland
import "../../modules/media"

// Media widget, one window per screen (DesktopWidget): the
// card (MediaWidgetContent). Moves to a free spot when covered.
// While the "pill" switcher's player list is open here it takes the keyboard (Esc)
// and a focus grab: a click elsewhere closes the list.
DesktopWidget {
    id: widget

    readonly property var conf: Media.info.widget ?? ({})

    group: "media"
    homeSpot: conf.position ?? "bottom-right"
    cardWidth: conf.size ?? 360
    follow: conf.follow ?? "covered"
    candidates: (conf.follow_monitors ?? []).length > 0 ? (conf.follow_targets ?? []) : []
    card: box
    grabbing: screenName !== "" && Media.listOn === screenName && visible
    onGrabCleared: Media.closeList()
    WlrLayershell.namespace: "spectra-media-widget"

    MediaWidgetContent {
        id: box
        width: widget.cardWidth
        screenName: widget.screenName
        dpr: widget.screen?.devicePixelRatio ?? 1
    }
}
