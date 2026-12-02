import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/modules/home"

// The room docked (place "dock"): under the weather in a panel
// (compact, later), and full today as a card at the bottom right. The home
// section reads Home, so the page puts a fake room there.
Page {
    id: page

    Component.onCompleted: Home.fake = FakeHome.info(true)
    Component.onDestruction: Home.fake = null

    Row {
        spacing: Look.space.xl

        DockScreen {
            label: "DK1 panel: weather, home (HD1)"
            screenW: 760
            screenH: 900
            sections: [
                {
                    group: "weather",
                    look: "panel",
                    top: true,
                    size: 360
                },
                {
                    group: "home",
                    look: "panel",
                    top: true,
                    size: 360
                }
            ]
        }
        DockScreen {
            label: "DK2 card, bottom-right: home"
            screenW: 620
            screenH: 900
            sections: [
                {
                    group: "home",
                    look: "card",
                    top: false,
                    size: 360
                }
            ]
        }
    }
}
