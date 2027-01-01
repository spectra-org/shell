import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/modules/bar"
import "fakeItems.js" as Items
import "../shell/modules/calendar"
import "../shell/modules/music"
import "../shell/modules/sharing"
import "../shell/modules/stats"

// A whole 1920 x 1080 desktop for the scene pages (the docs site's
// overview): the wallpaper, the windows (children, in the layer below the
// shell), the bar on the left, the widget dock on the right (calendar,
// weather, media with Spectra's own player) and `overlay` above everything
// (launcher, popups, the share frame). The work area is what the bar and
// the dock leave, inside Hyprland's outer gap. `bar` is merged over the
// bar's config (position "right" puts the dock on the left). Gallery only.
// Modes come from the daemon state (the page's galleryState, shell.qml) as
// live: the bar's modes and share indicator, the shared workspaces, game
// mode's side panel (Stats) with the dock gone or beside it, the music and
// calendar as their services answer (FakeServices).
//   dock (false: no widget dock), music (FakeMusic.use opts), bar,
//   trayItems, privacyFake, volume, muted, workspaceSpecial (an open
//   special workspace's name), sections (the dock's; a section's `props`
//   set its widget's properties, e.g. {look: "cover"}), mediaPlayers,
//   areaX, areaY, areaW, areaH (read): the work area
Item {
    id: desk

    property bool dock: true
    property var music: ({})
    property var bar: ({})
    property var trayItems: null
    property var privacyFake: null
    property real volume: 0.54
    property bool muted: false
    property string workspaceSpecial: ""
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
    readonly property string dockEdge: barRight ? "left" : "right"
    // Game mode's side panel on this monitor, the dock gone for it or beside it.
    readonly property bool gamePanel: Stats.panelOn("DP-1", dockEdge)
    readonly property bool dockShown: dock && !Stats.dockReplaced("DP-1", dockEdge)
    readonly property real panelWidth: gamePanel ? Look.statsWidth : 0
    readonly property int gapsOut: 10
    readonly property real barReserve: Look.barWidth + 2 * Look.barMargin
    readonly property real dockReserve: dockShown ? dockBody.zoneWidth : 0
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
        readonly property bool hidden: Music.hidden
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
        // The weather node's item (indicator@1's fake).
        indicatorFake: "weather"
        x: desk.barRight ? parent.width - width - Look.barMargin : Look.barMargin
        y: Look.barMargin
        width: Look.barWidth
        height: parent.height - 2 * Look.barMargin
        cfg: desk.barCfg
        monitorName: "DP-1"
        indicators: Items.indicators(true, desk.volume, desk.muted, [
            {
                id: 1,
                kind: "speaker",
                label: "Speakers",
                active: true
            }
        ], null)
        trayItems: desk.trayItems
        privacyFake: desk.privacyFake
        workspaceSlots: Fake.workspaceSlots
        workspaceSpecial: desk.workspaceSpecial
        // Hyprland's workspaces as the fake slots, all on this monitor.
        workspaceMarks: Sharing.marksIn("DP-1", Fake.workspaceSlots.map(w => ({
                    id: w.id,
                    name: String(w.id),
                    monitor: "DP-1"
                })))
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
        visible: desk.dockShown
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

    // The game overlay's side panel (StatsPanel: the drawer open), fake stats.
    SideDrawer {
        visible: desk.gamePanel
        x: desk.width - width
        width: implicitWidth
        height: desk.height
        fullWidth: Look.statsWidth
        Component.onCompleted: _progress = 1

        FakeGamePanel {
            anchors.fill: parent
            color: "transparent"
        }
    }

    Item {
        id: overlayLayer
        anchors.fill: parent
    }
}
