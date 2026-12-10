import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/modules/bar"

// The end of a laptop's bar as whole entries draw it: clock, then the
// status group (one pill: Wi-Fi, Bluetooth, battery, audio, nextcloud
// syncing, connect), one picture per state of the connect entry. Fake radios, power, sync and
// devices; no services.
//   (states) one, three, low, ask, away
Page {
    id: page

    function st(c: string): var {
        return {
            connect: FakeConnect.info(c),
            nextcloud: FakeServices.nextcloudPart("syncing"),
            power: FakeRadios.power
        };
    }
    readonly property var galleryStates: ({
            "one": st("one"),
            "three": st("three"),
            "low": st("low"),
            "ask": st("ask"),
            "away": st("away")
        })

    Rectangle {
        Component.onCompleted: Cells.add(Cells.variant, this)
        width: Look.barWidth + 2 * Look.barMargin + 40
        height: 420
        color: Theme.tertiaryContainer

        BarContent {
            x: Look.barMargin
            y: Look.barMargin
            width: Look.barWidth
            height: parent.height - 2 * Look.barMargin
            cfg: Object.assign({}, BarConfig.builtinDefault, {
                position: "left",
                corners: "round",
                entries: ["spacer", "clock", "status", "audio", "nextcloud", "connect"]
            })
            monitorName: "eDP-1"
            sinkReady: true
            volume: 0.54
            muted: false
            statusFake: ({
                    net: FakeRadios.net("connected"),
                    bt: FakeRadios.bt("main"),
                    airplane: false,
                    power: FakeRadios.power
                })
        }
    }
}
