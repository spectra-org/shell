pragma ComponentBehavior: Bound

import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"

// One skeleton for every player: switching players must not shift
// anything. Per look (app with bubbles,
// cover, lyrics) the docked 540 px card with Spectra's own player, a
// browser (Zen on youtube.com: no length, no previous, no album) and a
// plain MPRIS player (mpv with an album), then an overlay of their parts'
// boxes (cover, title, bubbles, strip, seek bar, controls, volume, up
// next) in one colour each player. Positions must match within 1 px; each
// row prints "SKELETON <look> ok" or the parts that moved.
Page {
    id: page

    Component.onCompleted: FakeMusic.use({})

    readonly property var parts: ["mediaCover", "mediaTitle", "mediaBubbles", "mediaStrip", "mediaSeek", "mediaControls", "mediaVolume", "mediaUpNext", "mediaNextLine"]
    readonly property var tints: [Theme.primary, Theme.peach, Theme.green]

    function stream(volume) {
        return {
            ready: true,
            audio: {
                volume: volume,
                muted: false
            }
        };
    }
    function find(item, name) {
        if (!item.visible)
            return null;
        if (item.objectName === name)
            return item;
        for (let i = 0; i < item.children.length; i++) {
            const f = find(item.children[i], name);
            if (f)
                return f;
        }
        return null;
    }
    // The visible parts' boxes in the card's coordinates.
    function boxes(card) {
        const out = {};
        for (const n of parts) {
            const it = find(card, n);
            if (!it || !it.visible)
                continue;
            const p = it.mapToItem(card, 0, 0);
            out[n] = {
                x: p.x,
                y: p.y,
                w: it.width,
                h: it.height
            };
        }
        return out;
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
        id: zen
        identity: "Mozilla zen"
        desktopEntry: "zen"
        dbusName: "org.mpris.MediaPlayer2.firefox.instance_1_96"
        metadata: ({
                "xesam:url": "https://www.youtube.com/watch?v=y"
            })
        trackTitle: "Does Iron + Diamond = Steel? The surprising chemistry of alloys"
        trackArtist: "Alec Steele"
        trackAlbum: ""
        trackArtUrl: "file://" + FakeMusic.cover(4)
        lengthSupported: false
        length: 0
        position: 129
        canGoPrevious: false
    }
    FakePlayer {
        id: mpv
        identity: "mpv"
        dbusName: "org.mpris.MediaPlayer2.mpv"
        trackTitle: "Weightless"
        trackArtist: "Marconi Union"
        trackAlbum: "Weightless (Ambient Transmissions Vol. 2)"
        trackArtUrl: ""
        position: 61
        length: 488
    }

    readonly property var players: [own, zen, mpv]

    Column {
        spacing: Look.space.xl

        Repeater {
            model: [["app", "bubbles"], ["cover", "header"], ["lyrics", "header"]]

            Column {
                id: lookRow
                required property var modelData
                property var found: []
                property string verdict: ""
                spacing: Look.space.sm

                function check() {
                    const all = cards.map(c => page.boxes(c));
                    const moved = [];
                    for (const n of page.parts) {
                        const ref = all[0][n];
                        for (let i = 1; i < all.length; i++) {
                            const b = all[i][n];
                            if (!ref && !b)
                                continue;
                            if (!ref || !b) {
                                moved.push(n + " (" + page.players[i].identity + ": " + (b ? "extra" : "missing") + ")");
                                continue;
                            }
                            if (Math.abs(b.x - ref.x) > 1 || Math.abs(b.y - ref.y) > 1 || (n !== "mediaTitle" && Math.abs(b.w - ref.w) > 1) || Math.abs(b.h - ref.h) > 1)
                                moved.push(n + " (" + page.players[i].identity + ": " + [b.x, b.y, b.w, b.h].map(Math.round).join(",") + " vs " + [ref.x, ref.y, ref.w, ref.h].map(Math.round).join(",") + ")");
                        }
                    }
                    const heights = cards.map(c => Math.round(c.height));
                    if (heights.some(h => h !== heights[0]))
                        moved.push("height " + heights.join("/"));
                    found = all;
                    verdict = moved.length === 0 ? "ok" : moved.join("; ");
                    console.log("SKELETON " + modelData[0] + " " + verdict);
                }

                property var cards: []

                Timer {
                    running: true
                    interval: 500
                    onTriggered: lookRow.check()
                }

                Label {
                    role: "title"
                    text: lookRow.modelData[0] + " + " + lookRow.modelData[1] + " · " + (lookRow.verdict === "ok" ? "same skeleton" : lookRow.verdict)
                    color: lookRow.verdict === "ok" ? Theme.green : Theme.red
                }
                Row {
                    spacing: Look.space.xl

                    Repeater {
                        id: cardRep
                        model: page.players

                        DockStrip {
                            id: strip
                            required property var modelData
                            required property int index

                            MediaWidgetContent {
                                id: card
                                width: CalendarLook.width.m
                                look: lookRow.modelData[0]
                                switcher: lookRow.modelData[1]
                                player: strip.modelData
                                players: page.players
                                streams: [page.stream(0.6)]
                                color: "transparent"
                                floating: false
                                bordered: false
                                radius: 0
                                Component.onCompleted: {
                                    const c = lookRow.cards.slice();
                                    c[strip.index] = card;
                                    lookRow.cards = c;
                                }
                            }
                        }
                    }

                    // The overlay: every player's boxes on one card's area.
                    Rectangle {
                        width: CalendarLook.width.m
                        height: lookRow.cards[0]?.height ?? 0
                        color: Theme.surfaceContainerLow
                        radius: Look.radiusNormal

                        Repeater {
                            model: lookRow.found.length

                            Item {
                                id: layer
                                required property int index
                                anchors.fill: parent

                                Repeater {
                                    model: Object.keys(lookRow.found[layer.index] ?? {})

                                    Rectangle {
                                        required property string modelData
                                        readonly property var b: lookRow.found[layer.index][modelData]
                                        x: b.x
                                        y: b.y
                                        width: b.w
                                        height: b.h
                                        color: "transparent"
                                        border.width: Look.stroke.hairline
                                        border.color: page.tints[layer.index]
                                        opacity: 0.8
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
