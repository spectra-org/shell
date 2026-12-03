import QtQuick
import "../shell/designs/minimal"
import "../shell/designs/minimal/music"

// The music library's layout settings as whole desktops (the docs site,
// 147): the app as a tiled window, one cell per value of `[layout] nav`,
// `[layout] now_playing`, `home_look` and `lyrics.look`, the others at
// their defaults ("window" is all defaults). The lyrics looks differ in
// now playing at a narrow size (MusicLyrics' NP1): a 560 x 880 floating
// window with now playing open.
// Each cell's MusicApp has its own fake layout (MusicLayout.fake is keyed
// by place). `home_look` is the shelves of the default home, as the
// service builds them (layout.js homeFrom).
Page {
    id: page

    function home(look) {
        return ["recent", "newest", "starred", "random"].map((k, i) => ({
                    id: "d" + i,
                    kind: k,
                    look: look
                }));
    }
    function layout(patch) {
        return Object.assign({
            nav: "sidebar",
            nowPlaying: "panel",
            home: page.home("shelf")
        }, patch);
    }

    readonly property var cases: [
        {
            label: "window",
            layout: {}
        },
        {
            label: "nav rail",
            layout: {
                nav: "rail"
            }
        },
        {
            label: "nav tabs",
            layout: {
                nav: "tabs"
            }
        },
        {
            label: "nav bottom",
            layout: {
                nav: "bottom"
            }
        },
        {
            label: "now bar",
            layout: {
                nowPlaying: "bar"
            }
        },
        {
            label: "now bar+panel",
            layout: {
                nowPlaying: "bar+panel"
            }
        },
        {
            label: "home grid",
            layout: {
                home: page.home("grid")
            }
        },
        {
            label: "lyrics cover",
            lyrics: true,
            layout: {
                lyrics: "cover"
            }
        },
        {
            label: "lyrics full",
            lyrics: true,
            layout: {
                lyrics: "full"
            }
        },
        {
            label: "lyrics strip",
            lyrics: true,
            strip: true,
            layout: {
                lyrics: "strip"
            }
        }
    ]
    readonly property var music: ({
            layout: page.cases.reduce((m, c) => Object.assign(m, {
                    [c.label]: page.layout(c.layout)
                }), {})
        })

    Grid {
        columns: 2
        spacing: Look.space.xl

        Repeater {
            model: page.cases

            SceneCase {
                id: c
                required property var modelData
                label: modelData.label

                SceneDesk {
                    id: desk
                    dock: false
                    music: page.music

                    SceneWindow {
                        readonly property bool narrow: c.modelData.lyrics === true
                        width: narrow ? 560 : desk.areaW
                        height: narrow ? 880 : desk.areaH
                        x: narrow ? desk.areaX + (desk.areaW - width) / 2 : desk.areaX
                        y: narrow ? desk.areaY + (desk.areaH - height) / 2 : desk.areaY
                        active: true
                        floating: narrow

                        MusicApp {
                            anchors.fill: parent
                            place: c.modelData.label
                            // Now playing covers the library in this colour.
                            backdrop: Look.surfaceColor("normal")
                            nowOpen: c.modelData.lyrics === true
                            lyricsOpen: c.modelData.lyrics === true && c.modelData.strip !== true
                        }
                    }
                }
            }
        }
    }
}
