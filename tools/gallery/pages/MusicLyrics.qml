import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// Lyrics: cover, the cover turns into lyrics (narrow 560 × 880) and the
// panel's Lyrics tab; full, the full view (narrow) and the Lyrics page in the
// wide app; strip (narrow). Synced at 1:49: the current line in
// primary. Then plain lyrics and none, and the media widget's lyric line.
Page {
    id: page

    Component.onCompleted: FakeMusic.use({
        layout: {
            c: FakeMusic.layout({
                lyrics: "cover"
            }),
            f: FakeMusic.layout({
                lyrics: "full"
            }),
            s: FakeMusic.layout({
                lyrics: "strip"
            }),
            w: FakeMusic.layout({
                lyrics: "full"
            }),
            p: FakeMusic.layout({
                tab: "lyrics"
            })
        }
    })

    component Np1: MusicAppWin {
        width: 560
        height: 880
        app.nowOpen: true
        app.lyricsOpen: true
    }

    FakePlayer {
        id: own
        identity: "Spectra"
        dbusName: "org.mpris.MediaPlayer2.spectra"
        trackTitle: "Lanterns in the Shallows"
        trackArtist: "Low Tide Choir"
        trackAlbum: "Glass Harbour"
        trackArtUrl: "file://" + FakeMusic.cover(1)
        position: 109
        length: 287
    }

    Column {
        spacing: Look.space.xl

        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "LY1 · NP1, lyrics button on"
                }
                Np1 {
                    place: "c"
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "LY2 · NP1 full view"
                }
                Np1 {
                    place: "f"
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "LY3 · NP1 strip"
                }
                Np1 {
                    place: "s"
                    app.lyricsOpen: false
                }
            }
        }
        Label {
            role: "label"
            text: "LY1 · PN1 Lyrics tab"
        }
        MusicAppWin {
            place: "p"
        }
        Label {
            role: "label"
            text: "LY2 · wide: the Lyrics page beside PN1"
        }
        MusicAppWin {
            place: "w"
            app.router.stack: [
                {
                    view: "lyrics"
                }
            ]
        }
        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Media widget · own player, synced line"
                }
                MediaWidgetContent {
                    width: 360
                    player: own
                }
            }
        }
    }
}
