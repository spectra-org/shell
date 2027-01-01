import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"

// The lock's battery entry in one `[lock.battery] look` (LockPower,
// LockDevices) as on the laptop's lock (compact density), the board's
// three states: A one device, B three (the phone charging, the work
// laptop away 2 h) and a mouse, C the laptop low (9 %) and the tablet
// low; then B at "glance" (no peripherals) and a desktop without UPower.
// Fake batteries and devices (FakeConnect).
//   look: "devices" | "power"
Page {
    id: page

    property string look: "devices"
    readonly property var galleryState: ({
            look: {
                density: "compact"
            },
            lock: Object.assign({}, Fake.state("filled", "rubik").lock, {
                battery: {
                    look: page.look
                }
            })
        })

    // glyph: the power node's for this level.
    function laptop(level: real, time: int, glyph: string): var {
        return {
            kind: "laptop",
            name: "",
            level: level,
            charging: false,
            time: time,
            glyph: glyph
        };
    }
    readonly property var mouse: ({
            kind: "mouse",
            name: "MX Master 3S",
            level: 0.64,
            charging: false
        })
    function connect(ds: var): var {
        return Object.assign(FakeConnect.info("one"), {
            devices: ds
        });
    }
    readonly property var cases: [
        {
            label: "A one device",
            privacy: "full",
            devices: [laptop(0.82, 11520, "battery_5_bar")],
            connect: connect([FakeConnect.pixel()])
        },
        {
            label: "B three, one charging, one away",
            privacy: "full",
            devices: [laptop(0.82, 11520, "battery_5_bar"), mouse],
            connect: connect([FakeConnect.pixel({
                    charge: 41,
                    charging: true
                }), FakeConnect.tab(), FakeConnect.work({
                    reach: false,
                    charging: false,
                    ago: 120
                })])
        },
        {
            label: "C laptop low",
            privacy: "full",
            devices: [laptop(0.09, 2280, "battery_0_bar")],
            connect: connect([FakeConnect.pixel(), FakeConnect.tab({
                    charge: 12
                }), FakeConnect.work({
                    charging: false
                })])
        },
        {
            label: "B at glance",
            privacy: "glance",
            devices: [laptop(0.82, 11520, "battery_5_bar"), mouse],
            connect: connect([FakeConnect.pixel({
                    charge: 41,
                    charging: true
                }), FakeConnect.tab(), FakeConnect.work({
                    reach: false,
                    charging: false,
                    ago: 120
                })])
        },
        {
            label: "desktop, no UPower",
            privacy: "full",
            devices: [],
            connect: FakeConnect.info("three")
        }
    ]

    Row {
        spacing: Look.space.xl

        Repeater {
            model: page.cases

            Column {
                id: c
                required property var modelData
                spacing: Look.space.sm

                Label {
                    role: "label"
                    text: c.modelData.label
                }
                // A slice of the lock's drawer.
                Rectangle {
                    Component.onCompleted: Cells.add(c.modelData.label, this)
                    width: card.width + 2 * Look.space.xl
                    height: card.height + 2 * Look.space.xl
                    color: Theme.surfaceContainer
                    radius: Look.radiusLarge

                    LockBatteryCard {
                        id: card
                        x: Look.space.xl
                        y: Look.space.xl
                        privacy: c.modelData.privacy
                        devices: c.modelData.devices
                        connect: c.modelData.connect
                        now: FakeConnect.now
                    }
                }
            }
        }
    }
}
