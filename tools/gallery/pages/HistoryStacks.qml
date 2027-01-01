import QtQuick
import Quickshell
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/notifications"
import "../shell/designs/minimal/blocks"

// The stacks look (default) in the drawer at the mockup's size
// (860 high): main (media card, critical, stacks with pictures), Vesktop
// fanned out with Sam's card opened, empty, do not disturb with three.
Page {
    FakePlayer {
        id: music
        identity: "Spectra Music"
        dbusName: "org.mpris.MediaPlayer2.spectra"
        desktopEntry: "spectra-music"
        trackTitle: "Glass Harbour"
        trackArtist: "Night Pilots"
        trackAlbum: "Low Tide Choir"
        trackArtUrl: Quickshell.shellDir + "/icons/covers/c3.png"
        position: 84
        length: 232
    }

    component Screen: Rectangle {
        width: Look.historyWidth + Look.barFillet + Look.space.xl
        height: 860
        color: Theme.surface
        clip: true
    }

    Row {
        spacing: Look.space.xl

        Repeater {
            model: [
                {
                    history: FakeStacks.history3,
                    fanned: {},
                    opened: -1,
                    dnd: false,
                    player: true,
                    h: 860
                },
                {
                    history: FakeStacks.history3,
                    fanned: {
                        Vesktop: true
                    },
                    opened: 114,
                    dnd: false,
                    player: false,
                    h: 860
                },
                {
                    history: [],
                    fanned: {},
                    opened: -1,
                    dnd: false,
                    player: false,
                    h: 420
                },
                {
                    history: FakeStacks.history3.filter(n => [117, 112, 113].includes(n.id)),
                    fanned: {},
                    opened: -1,
                    dnd: true,
                    player: false,
                    h: 420
                }
            ]

            Screen {
                id: screen
                required property var modelData
                height: modelData.h

                SideDrawer {
                    anchors.fill: parent
                    fullWidth: Look.historyWidth
                    Component.onCompleted: _progress = 1

                    HistoryStacks {
                        anchors.fill: parent
                        framed: false
                        history: screen.modelData.history
                        fanned: screen.modelData.fanned
                        openedId: screen.modelData.opened
                        dnd: screen.modelData.dnd
                        player: screen.modelData.player ? music : null
                        serving: true
                    }
                }
            }
        }
    }
}
