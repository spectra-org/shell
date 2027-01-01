import QtQuick
import "../shell/core"
import "../shell/modules/music"
import "../shell/modules/home"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/apps"

// Music, calendar and home with no account (173): `[apps.<app>]
// no_account` "hide" (the default: the bar's home entry and the Connect
// cards are gone) and "connect" (the quiet Connect entry and cards). The
// apps' services answer "no account" (FakeServices, Music.fakeInfo,
// Home.fake); AppAccountsFacts derives the rest as live. Render with
// GALLERY_CELLS=1 for one picture per state.
//   (states) hide, connect
Page {
    id: page

    function apps(mode: string): var {
        const one = {
            no_account: mode
        };
        return {
            apps: {
                music: one,
                calendar: one,
                home: one
            },
            calendar: Object.assign({}, FakeCalendar.calendarInfo, {
                accounts: []
            })
        };
    }
    readonly property var galleryStates: ({
            "hide": page.apps("hide"),
            "connect": page.apps("connect")
        })

    Component.onCompleted: {
        Music.fakeInfo = Object.assign(FakeMusic.info({
            place: "widget",
            status: "no_account"
        }), {
            accounts: [],
            server: null
        });
        Home.fake = Object.assign(FakeHome.info(false), {
            status: "no_url",
            area: null,
            areas: [],
            entities: [],
            accounts: [],
            host: null,
            link: null
        });
    }
    Component.onDestruction: {
        Music.fakeInfo = null;
        Home.fake = null;
    }

    AppAccountsFacts {}

    Column {
        id: cell
        spacing: Look.space.md
        Component.onCompleted: Cells.add(Cells.variant, this)

        Label {
            role: "label"
            text: "no_account = \"" + Cells.variant + "\""
        }

        Row {
            spacing: Look.space.xl

            // The bar: home entry, then the clock.
            Rectangle {
                width: Look.barWidth + 2 * Look.barMargin + Look.space.xl
                height: 240
                radius: Look.radiusSmall
                color: Look.barFloating ? Theme.surface : Theme.secondaryContainer
                clip: true

                BarContent {
                    x: Look.barMargin
                    y: Look.barMargin
                    width: Look.barWidth
                    height: parent.height - 2 * Look.barMargin
                    cfg: ({
                            position: "left",
                            corners: "square",
                            entries: ["spacer", "home", "clock"],
                            clock: {
                                format: "hh\nmm"
                            }
                        })
                }
            }

            // The desktop widgets' Connect cards.
            Column {
                spacing: Look.space.lg
                width: 360

                AppConnectCard {
                    app: "music"
                }
                AppConnectCard {
                    app: "calendar"
                }
                AppConnectCard {
                    app: "home"
                }
            }
        }
    }
}
