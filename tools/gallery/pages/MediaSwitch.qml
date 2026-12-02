pragma ComponentBehavior: Bound

import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"

// The player switch: the media widget docked on
// the right edge, steady height, each switcher (chips, dots,
// others below, pill + list) in two states: (a) Firefox playing,
// shown first; (b) Spectra's own player paused, picked. No PipeWire
// streams here: the volume is dimmed (no stream found). Then chips with five players (glyphs only)
// and with two Firefox players (told apart by the site).
Page {
    id: page

    Component.onCompleted: FakeMusic.use({})

    FakePlayer {
        id: firefox
        identity: "Firefox"
        dbusName: "org.mpris.MediaPlayer2.firefox.instance_1_84"
        desktopEntry: "firefox"
        metadata: ({
                "xesam:url": "https://www.youtube.com/watch?v=x"
            })
        trackTitle: "How tides really work"
        trackArtist: "Coastline Science"
        trackAlbum: ""
        position: 461
        length: 740
    }
    FakePlayer {
        id: own
        identity: "Spectra"
        dbusName: "org.mpris.MediaPlayer2.spectra"
        trackTitle: "Lanterns in the Shallows"
        trackArtist: "Low Tide Choir"
        trackAlbum: "Glass Harbour"
        trackArtUrl: "file://" + FakeMusic.cover(1)
        isPlaying: false
        position: 109
        length: 287
    }
    FakePlayer {
        id: spotify
        isPlaying: false
    }
    FakePlayer {
        id: firefox2
        identity: "Firefox"
        dbusName: "org.mpris.MediaPlayer2.firefox.instance_1_91"
        desktopEntry: "firefox"
        metadata: ({
                "xesam:url": "https://vimeo.com/123"
            })
        trackTitle: "Harbour timelapse"
        trackArtist: ""
        isPlaying: false
    }
    FakePlayer {
        id: mpv
        identity: "mpv"
        dbusName: "org.mpris.MediaPlayer2.mpv"
        trackTitle: "holiday.mkv"
        trackArtist: ""
        isPlaying: false
    }

    readonly property var three: [firefox, own, spotify]

    // A docked section on the right edge: the dock's surface and frame.
    component Docked: Rectangle {
        id: d
        property var player: null
        property var players: []
        property string switcher: "chips"
        property bool listOpen: false
        width: 360 + 2 * Look.dockFrame
        height: w.height + 2 * Look.dockFrame
        color: Look.surfaceColor(Look.barLevel)
        topLeftRadius: Look.dockRadius
        bottomLeftRadius: Look.dockRadius

        MediaWidgetContent {
            id: w
            x: Look.dockFrame
            y: Look.dockFrame
            width: 360
            player: d.player
            players: d.players
            switcher: d.switcher
            listOpen: d.listOpen
            color: "transparent"
            floating: false
            bordered: false
            radius: 0
        }
    }

    component Case: Column {
        id: c
        property string label: ""
        property string switcher: "chips"
        property bool listA: false
        spacing: Look.space.sm
        Label {
            role: "label"
            text: c.label
        }
        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.xs
                Label {
                    role: "caption"
                    color: Theme.onSurfaceVariant
                    text: "(a) Firefox playing · shown first"
                }
                Docked {
                    player: firefox
                    players: page.three
                    switcher: c.switcher
                    listOpen: c.listA
                }
            }
            Column {
                spacing: Look.space.xs
                Label {
                    role: "caption"
                    color: Theme.onSurfaceVariant
                    text: "(b) Spectra paused · picked"
                }
                Docked {
                    player: own
                    players: page.three
                    switcher: c.switcher
                }
            }
        }
    }

    Grid {
        columns: 2
        spacing: Look.space.xxl

        Case {
            label: "PS1 · chips (default until 097: now bubbles)"
            switcher: "chips"
        }
        Case {
            label: "PS2 · dots"
            switcher: "dots"
        }
        Case {
            label: "PS3 · others below"
            switcher: "below"
        }
        Case {
            label: "PS4 · pill + list ((a) list open)"
            switcher: "pill"
            listA: true
        }
        Column {
            spacing: Look.space.sm
            Label {
                role: "label"
                text: "PS1 · five players: glyphs only (name on hover) · two Firefox: by site"
            }
            Row {
                spacing: Look.space.xl
                Docked {
                    player: firefox
                    players: [firefox, own, spotify, firefox2, mpv]
                }
                Docked {
                    player: firefox2
                    players: [firefox, firefox2]
                }
            }
        }
    }
}
