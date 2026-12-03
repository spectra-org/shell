import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/modules/bar"
import "../shell/modules/calendar"

// A whole 1920 x 1080 desktop for the scene pages (the docs site's
// overview): the wallpaper, the windows (children, in the layer below the
// shell), the bar on the left, the widget dock on the right (calendar,
// weather, media with Spectra's own player) and `overlay` above everything
// (launcher, popups, the share frame). The work area is what the bar and
// the dock leave, inside Hyprland's outer gap. `bar` is merged over the
// bar's config (position "right" puts the dock on the left). Gallery only.
//   dock, modes, shareLook, music (FakeMusic.use opts), bar, trayItems,
//   privacyFake, volume, muted, workspaceSpecial (an open special
//   workspace's name), workspaceMarks and workspaceMark (shared
//   workspaces, BarContent), sections (the dock's; a section's `props`
//   set its widget's properties, e.g. {look: "cover"}), mediaPlayers
//   panelWidth (the game's stats panel on the right edge: the dock moves
//   beside it), areaX, areaY, areaW, areaH (read): the work area
Item {
    id: desk

    property bool dock: true
    property var modes: []
    property string shareLook: "chip"
    property var music: ({})
    property var bar: ({})
    property var trayItems: null
    property var privacyFake: null
    property real volume: 0.54
    property bool muted: false
    property string workspaceSpecial: ""
    property var workspaceMarks: null
    property string workspaceMark: ""
    property real panelWidth: 0
    // Media first, so it is kept at 1080; the calendar fills between.
    property var sections: [
        {
            group: "media",
            look: "panel",
            top: false,
            size: 360
        },
        {
            group: "weather",
            look: "panel",
            top: true,
            size: 360
        },
        {
            group: "calendar",
            look: "panel",
            top: true,
            size: "m",
            height: 310
        }
    ]
    property var mediaPlayers: [own]
    default property alias windows: windowLayer.data
    property alias overlay: overlayLayer.data
    readonly property alias player: own

    readonly property var barCfg: Object.assign({}, BarConfig.builtinDefault, {
        position: "left",
        corners: "all",
        entries: ["workspaces", "spacer", "weather", "clock", "audio", "modes"]
    }, desk.bar)
    readonly property bool barRight: barCfg.position === "right"
    readonly property int gapsOut: 10
    readonly property real barReserve: Look.barWidth + 2 * Look.barMargin
    readonly property real dockReserve: dock ? dockBody.zoneWidth : 0
    readonly property real areaX: (barRight ? dockReserve : barReserve) + gapsOut
    readonly property real areaY: gapsOut
    readonly property real areaW: width - barReserve - dockReserve - panelWidth - 2 * gapsOut
    readonly property real areaH: height - 2 * gapsOut

    width: 1920
    height: 1080
    clip: true

    Component.onCompleted: FakeMusic.use(desk.music)

    FakePlayer {
        id: own
        identity: "Spectra"
        dbusName: "org.mpris.MediaPlayer2.spectra"
        // While hidden, the service publishes MPRIS without track text or cover.
        readonly property bool hidden: desk.music.hidden === true
        trackTitle: hidden ? "" : "Lanterns in the Shallows"
        trackArtist: hidden ? "" : "Low Tide Choir"
        trackAlbum: hidden ? "" : "Glass Harbour"
        trackArtUrl: hidden ? "" : "file://" + FakeMusic.cover(1)
        isPlaying: true
        position: 109
        length: 287
    }

    SceneWallpaper {
        anchors.fill: parent
    }

    Item {
        id: windowLayer
        anchors.fill: parent
    }

    BarContent {
        x: desk.barRight ? parent.width - width - Look.barMargin : Look.barMargin
        y: Look.barMargin
        width: Look.barWidth
        height: parent.height - 2 * Look.barMargin
        cfg: desk.barCfg
        monitorName: "DP-1"
        sinkReady: true
        volume: desk.volume
        muted: desk.muted
        trayItems: desk.trayItems
        privacyFake: desk.privacyFake
        audioOutputs: [
            {
                id: 1,
                kind: "speaker",
                label: "Speakers",
                active: true
            }
        ]
        workspaceSlots: Fake.workspaceSlots
        workspaceSpecial: desk.workspaceSpecial
        workspaceMarks: desk.workspaceMarks
        workspaceMark: desk.workspaceMark
        modes: desk.modes
        shareLook: desk.shareLook
    }

    // Corners "all": the screen corners away from the bar (under the dock
    // where it covers them).
    Repeater {
        model: Look.barFloating || desk.barCfg.corners !== "all" ? [] : [true, false]

        ScreenCornerShape {
            required property bool modelData
            atTop: modelData
            atRight: !desk.barRight
            x: atRight ? parent.width - width : 0
            y: atTop ? 0 : parent.height - height
        }
    }

    WidgetDockBody {
        id: dockBody
        visible: desk.dock
        x: desk.barRight ? 0 : parent.width - width - desk.panelWidth
        width: implicitWidth
        height: parent.height
        edge: desk.barRight ? "left" : "right"
        sections: desk.sections
        calendarView: "agenda"
        screenName: "DP-1"
        mediaPlayer: own
        mediaPlayers: desk.mediaPlayers
    }

    Item {
        id: overlayLayer
        anchors.fill: parent
    }
}
