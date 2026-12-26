pragma Singleton

import QtQuick
import "../shell/contracts" as Contracts

// Fake Wi-Fi, Bluetooth and battery states in the shape the radio designs
// read (network@1, Bt.view, state.power), from the LaptopNetwork mockup's
// boards (166 NW3, BT1, AP1). Wi-Fi is the contract's fakes. Gallery only.
QtObject {
    readonly property var contract: Contracts.Network {}
    // A copy of a scenario's state (contracts/network/fakes).
    function scenario(name) {
        return JSON.parse(JSON.stringify(contract.scenarios[name].state));
    }
    readonly property var home: scenario("connected").current
    readonly property var nearby: scenario("connected").networks
    readonly property var pixel: nearby[0]
    readonly property var cafe: nearby[1]
    readonly property var neighbour: nearby[2]
    readonly property var office: nearby[3]
    readonly property var fritz: nearby[4]

    // st: connected | weak | scan | pw | connecting | wrong | forget |
    //     limited | eth | none | off | air
    function net(st) {
        // The board "Scanning" is connected and still looking.
        if (st === "scan")
            return Object.assign(scenario("connected"), {
                scanning: true,
                networks: [pixel, cafe]
            });
        const names = {
            pw: "connected",
            wrong: "wrong-password",
            none: "offline",
            off: "disabled"
        };
        return scenario(names[st] ?? st);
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
