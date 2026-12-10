import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"

// The phone on the lock (PL2): a row in the battery card, at "full" (with
// the peripherals) and "glance" (the laptop and the phone only); away, the
// phone leaves the card; a desktop without UPower (no batteries) shows
// the phone alone. Fake phone (FakeConnect) and batteries.
Page {
    id: page

    readonly property var batteries: [
        {
            kind: "laptop",
            name: "",
            level: 0.80,
            charging: false
        },
        {
            kind: "mouse",
            name: "MX Master 3S",
            level: 0.64,
            charging: false
        }
    ]

    Grid {
        columns: 4
        columnSpacing: Look.space.xxl
        rowSpacing: Look.space.xl

        Label {
            role: "label"
            text: "PL2 full"
        }
        Label {
            role: "label"
            text: "PL2 glance"
        }
        Label {
            role: "label"
            text: "phone away (glance)"
        }
        Label {
            role: "label"
            text: "desktop, no UPower"
        }

        LockBatteryCard {
            privacy: "full"
            devices: page.batteries
            connect: FakeConnect.info("ok")
        }
        LockBatteryCard {
            privacy: "glance"
            devices: page.batteries
            connect: FakeConnect.info("ok")
        }
        LockBatteryCard {
            privacy: "glance"
            devices: page.batteries
            connect: FakeConnect.info("away")
        }
        LockBatteryCard {
            privacy: "full"
            devices: []
            connect: FakeConnect.info("ok")
        }
    }
}
