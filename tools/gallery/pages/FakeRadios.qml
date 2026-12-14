pragma Singleton

import QtQuick

// Fake Wi-Fi, Bluetooth and battery states in the shape the radio designs
// read (Wifi.view, Bt.view, state.power), from the LaptopNetwork mockup's
// boards (166 NW3, BT1, AP1). Gallery only.
QtObject {
    function n(name, signal, secure, known) {
        return {
            name: name,
            signal: signal,
            secure: secure,
            known: known,
            connecting: false
        };
    }
    readonly property var home: n("Home-5G", 1, true, true)
    readonly property var cafe: n("Café Guest", 0.5, false, false)
    readonly property var neighbour: n("Neighbour-5G", 0.75, true, false)
    readonly property var office: n("Office-WLAN", 0.25, true, true)
    readonly property var pixel: n("Pixel 8a hotspot", 0.75, true, true)
    readonly property var fritz: n("FRITZ!Box 7590 KL", 0.25, true, false)

    // st: connected | weak | scan | pw | connecting | wrong | forget |
    //     limited | eth | none | off | air
    function net(st) {
        const base = {
            present: true,
            enabled: true,
            hardware: true,
            connectivity: "full",
            wired: null,
            scanning: false,
            current: Object.assign({}, home),
            networks: [pixel, cafe, neighbour, office, fritz],
            failed: null
        };
        const set = o => Object.assign(base, o);
        switch (st) {
        case "weak":
            return set({
                current: Object.assign({}, home, {
                    signal: 0.25
                })
            });
        case "scan":
            return set({
                scanning: true,
                networks: [pixel, cafe]
            });
        case "connecting":
            return set({
                current: Object.assign({}, neighbour, {
                    connecting: true
                }),
                networks: [home, pixel, cafe, office]
            });
        case "wrong":
            return set({
                failed: {
                    name: "Neighbour-5G",
                    wrongPassword: true
                }
            });
        case "limited":
            return set({
                connectivity: "portal",
                current: Object.assign({}, cafe, {
                    signal: 1
                }),
                networks: [home, pixel, neighbour, office]
            });
        case "eth":
            return set({
                wired: {
                    speed: 1000
                },
                current: null,
                networks: [home, pixel, cafe, neighbour]
            });
        case "none":
            return set({
                current: null,
                networks: [cafe, neighbour, fritz]
            });
        case "off":
            return set({
                enabled: false,
                current: null
            });
        case "air":
            return set({
                enabled: false,
                current: null
            });
        }
        return base;
    }

    function d(path, name, icon, connected, battery) {
        return {
            path: "/org/bluez/hci0/" + path,
            name: name,
            icon: icon,
            connected: connected,
            connecting: false,
            battery: battery,
            named: true
        };
    }
    readonly property var phones: d("dev_1", "WH-1000 Headphones", "audio-headphones", true, 72)
    readonly property var mouse: d("dev_2", "MX Anywhere Mouse", "input-mouse", true, 40)
    readonly property var phone: d("dev_3", "Pixel 8a", "phone", false, -1)
    readonly property var k380: d("dev_4", "K380 Keyboard", "input-keyboard", false, -1)
    readonly property var jbl: d("dev_5", "JBL Flip 6", "audio-card", false, -1)
    readonly property var unnamed: Object.assign(d("dev_6", "6A:12:44:0C:9E:01", "", false, -1), {
        named: false
    })

    // The names a share must not show (FakeServices.privateTexts).
    readonly property var privateTexts: [home, cafe, neighbour, office, pixel, fritz, phones, mouse, phone, k380, jbl, unnamed].map(x => x.name)

    // st: main | idle | code | type | connecting | failed | off | air
    function bt(st) {
        const base = {
            present: true,
            enabled: true,
            discovering: true,
            paired: [phones, mouse, phone],
            found: [k380, jbl, unnamed],
            pairing: null
        };
        const pair = (dev, step, passkey) => ({
                    path: dev.path,
                    name: dev.name,
                    icon: dev.icon,
                    device: dev.path,
                    step: step,
                    passkey: passkey,
                    error: step === "failed" ? "AuthenticationFailed" : null
                });
        switch (st) {
        case "idle":
            return Object.assign(base, {
                paired: [phone],
                discovering: false
            });
        case "code":
            return Object.assign(base, {
                found: [jbl, k380],
                pairing: pair(jbl, "confirm", 482915)
            });
        case "type":
            return Object.assign(base, {
                found: [k380],
                pairing: pair(k380, "display", 731204)
            });
        case "failed":
            return Object.assign(base, {
                found: [k380],
                pairing: pair(k380, "failed", null)
            });
        case "connecting":
            return Object.assign(base, {
                paired: [Object.assign({}, phones, {
                        connected: false,
                        connecting: true
                    }), mouse, phone],
                found: [k380]
            });
        case "off":
        case "air":
            return Object.assign(base, {
                enabled: false
            });
        }
        return base;
    }

    readonly property var power: ({
            present: true,
            upower: true,
            percent: 64,
            charge: "discharging",
            on_battery: true,
            time_left_s: 9000,
            rate_w: 8.2,
            profile: "balanced",
            profiles: ["performance", "balanced", "power-saver"],
            degraded: null,
            low: 15,
            critical: 5,
            lid_closed: false
        })
    readonly property var noBattery: ({
            present: false
        })
}
