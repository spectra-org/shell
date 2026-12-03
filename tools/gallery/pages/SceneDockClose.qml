import QtQuick
import "../shell/core"
import "../shell/designs/minimal"

// The widget dock on the hero desk, close up (the docs site, 147): the
// weather at its top right, the player at its bottom right, one close-up
// per value of their docked settings (the others at their defaults): the
// looks, the weather's hours, the player switcher (with a second player,
// Firefox, so it shows) and the docked shape ("card": the widget alone,
// only as tall as itself). No window and only these two in the dock, so no
// element is cut at a crop's edge. 16:9 (SceneCase crop).
Page {
    id: page

    readonly property var upper: ({
            x: 1216,
            y: 0,
            w: 704,
            h: 396
        })
    readonly property var lower: ({
            x: 1120,
            y: 630,
            w: 800,
            h: 450
        })
    // The weather's docked shape: tall enough that the panel runs on under it.
    readonly property var tall: ({
            x: 960,
            y: 0,
            w: 960,
            h: 540
        })

    function weather(label, props) {
        return {
            label: label,
            crop: upper,
            weather: props
        };
    }
    function media(label, props) {
        return {
            label: label,
            crop: lower,
            media: props
        };
    }

    readonly property var cases: [weather("weather", {}), weather("weather hero", {
            look: "hero"
        }), weather("weather minimal", {
            look: "minimal"
        }), weather("weather columns", {
            hours: "columns"
        }), weather("weather toggle", {
            hours: "toggle"
        }),
        {
            label: "weather panel",
            crop: tall
        },
        {
            label: "weather card",
            crop: tall,
            sections: [
                {
                    group: "weather",
                    look: "card",
                    top: true,
                    size: 360
                }
            ]
        },
        media("media", {}), media("media cover", {
            look: "cover"
        }), media("media lyrics", {
            look: "lyrics"
        })].concat(["bubbles", "below", "chips", "dots", "header", "pill", "tabs"].map(s => media("switcher " + s, {
            switcher: s
        })), [
        {
            label: "media card",
            crop: lower,
            sections: [
                {
                    group: "media",
                    look: "card",
                    top: false,
                    size: 360
                }
            ]
        }
    ])

    // The second player the switcher offers.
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
        trackArtUrl: "file://" + FakeMusic.cover(3)
        isPlaying: false
        position: 194
        length: 488
    }

    Grid {
        columns: 3
        spacing: Look.space.xl

        Repeater {
            model: page.cases

            SceneCase {
                id: c
                required property var modelData
                label: modelData.label
                crop: modelData.crop

                SceneDesk {
                    id: desk
                    sections: c.modelData.sections ?? [
                        {
                            group: "media",
                            look: "panel",
                            top: false,
                            size: 360,
                            props: c.modelData.media ?? {}
                        },
                        {
                            group: "weather",
                            look: "panel",
                            top: true,
                            size: 360,
                            props: c.modelData.weather ?? {}
                        }
                    ]
                    mediaPlayers: c.modelData.media?.switcher ? [desk.player, firefox] : [desk.player]
                }
            }
        }
    }
}
