import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"

// The devices on the lock's Power card (176 LD1): a ring per listed
// device with a battery, in the order, at "full" (with the peripherals) and
// "glance"; away ones dashed; a desktop without UPower shows the
// devices alone; `max_rows` caps them. Fake devices (FakeConnect).
Page {
    id: page

    readonly property var batteries: [
        {
            kind: "laptop",
            name: "",
            level: 0.80,
            charging: false,
            glyph: "battery_5_bar"
        },
        {
            kind: "mouse",
            name: "MX Master 3S",
            level: 0.64,
            charging: false
        }
    ]

    Grid {
        columns: 5
        columnSpacing: Look.space.xxl
        rowSpacing: Look.space.xl

        Label {
            role: "label"
            text: "full"
        }
        Label {
            role: "label"
            text: "glance"
        }
        Label {
            role: "label"
            text: "all away (glance)"
        }
        Label {
            role: "label"
            text: "desktop, no UPower"
        }
        Label {
            role: "label"
            text: "max_rows = 3"
        }

        LockBatteryCard {
            privacy: "full"
            devices: page.batteries
            connect: FakeConnect.info("three")
        }
        LockBatteryCard {
            privacy: "glance"
            devices: page.batteries
            connect: FakeConnect.info("three")
        }
        LockBatteryCard {
            privacy: "glance"
            devices: page.batteries
            connect: FakeConnect.info("away")
        }
        LockBatteryCard {
            privacy: "full"
            devices: []
            connect: FakeConnect.info("three")
        }
        LockBatteryCard {
            privacy: "glance"
            devices: []
            connect: FakeConnect.info("more")
        }
    }
}
