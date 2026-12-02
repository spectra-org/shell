import QtQuick
import Quickshell.Wayland
import "../../modules/music"
import "blocks"
import "music"

// The music library as a desktop widget (`[music] place = "widget"`):
// a card of MusicLook.widget (cut to the usable area) at `position` on the
// Bottom layer, always there while on (DesktopWidget; it does not follow).
// A click into it (or spectra:music) gives it the keyboard and a focus grab;
// Esc or a click elsewhere hands them back.
DesktopWidget {
    id: widget

    group: "music"
    homeSpot: ["top-left", "top-right", "bottom-left", "bottom-right", "center"].includes(Music.spot) ? Music.spot : Music.spot === "left" ? "top-left" : "top-right"
    cardWidth: Math.min(MusicLook.widget.w, usableW)
    follow: "off"
    card: box
    grabbing: Music.openOn === screenName
    onGrabCleared: Music.closePanel()
    WlrLayershell.namespace: "spectra-music-widget"

    Surface {
        id: box
        width: widget.cardWidth
        height: Math.min(MusicLook.widget.h, widget.usableH)
        radius: Look.radiusLarge
        level: "normal"
        floating: true

        // A press anywhere in the card takes the keyboard (the press goes on).
        TapHandler {
            gesturePolicy: TapHandler.DragThreshold
            onPressedChanged: {
                if (pressed && Music.openOn !== widget.screenName)
                    Music.openPanel(widget.screenName);
            }
        }

        MusicApp {
            place: "widget"
            anchors.fill: parent
            backdrop: box.color
            shown: true
            focus: true
            dpr: widget.screen?.devicePixelRatio ?? 1
            onCloseRequested: Music.closePanel()
        }
    }
}
