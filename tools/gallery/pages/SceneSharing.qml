import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/sharing"
import "../shell/modules/calendar"
import "../shell/modules/sharing/frame.js" as F

// Sharing mode, this whole monitor shared: the indicator in `shareLook`
// (default: the chip in the bar's modes entry), the frame round the usable area, the calendar busy, the music
// titles hidden, no popups, and Passwords with its private details out.
// `frame` false: no red frame ([sharing.indicator] frame).
SceneDesk {
    id: desk

    property bool frame: true

    modes: ["sharing"]
    music: ({
            hidden: true
        })

    Component.onCompleted: CalendarLink.info = Object.assign({}, Fake.calendarInfo, {
        private: "busy"
    })
    Component.onDestruction: CalendarLink.info = Fake.calendarInfo

    SceneWindow {
        x: desk.areaX
        y: desk.areaY
        width: desk.areaW
        height: desk.areaH
        active: true

        PasswordsPage {
            margin: 0
            winW: desk.areaW
            winH: desk.areaH
            selected: "personal:gh"
            sharing: true
        }
    }

    overlay: [
        SharingFrames {
            anchors.fill: parent
            frames: F.frames({
                frame: desk.frame,
                frame_monitors: "shared"
            }, {
                monitors: ["DP-1"],
                window: false,
                full: ["DP-1"],
                regions: [],
                workspaces: [],
                windows: []
            }, {
                name: "DP-1",
                id: 0,
                x: 0,
                y: 0,
                w: desk.width,
                h: desk.height,
                reserved: [desk.barReserve, 0, desk.dockReserve, 0],
                active: "2",
                special: ""
            }, [], Look.sharingFrameGap, Look.sharingFrame)
        },
        // The tab look: joined to the top edge near the right.
        SharingTabContent {
            visible: desk.shareLook === "tab"
            x: desk.width - width - Look.space.xxl
            label: "Sharing this screen"
            pulse: false
        }
    ]
}
