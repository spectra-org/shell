pragma Singleton

import QtQuick
import "../shell/contracts/fakes/network.js" as NetworkFakes
import "../shell/contracts/fakes/bluetooth.js" as BluetoothFakes
import "../shell/contracts/fakes/pairing.js" as PairingFakes

// Fake Wi-Fi, Bluetooth and battery states in the shape the radio designs
// read (network@1, bluetooth@1, pairing@1, power@1), from the LaptopNetwork mockup's
// boards (166 NW3, BT1, AP1). Wi-Fi and Bluetooth are the contracts' fakes. Gallery only.
QtObject {
    // A copy of a scenario's state (contracts/network/fakes).
    function scenario(name) {
        return JSON.parse(JSON.stringify(NetworkFakes.scenarios[name].state));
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

    // Bluetooth: the contracts' fakes (contracts/bluetooth, contracts/pairing).
    function btScenario(name) {
        return JSON.parse(JSON.stringify(BluetoothFakes.scenarios[name].state));
    }
    readonly property var btMain: btScenario("main")
    readonly property var phones: btMain.paired[0]
    readonly property var mouse: btMain.paired[1]
    readonly property var phone: btMain.paired[2]
    readonly property var k380: btMain.found[0]
    readonly property var jbl: btMain.found[1]
    readonly property var unnamed: btMain.found[2]

    // The names a share must not show (FakeServices.privateTexts).
    readonly property var privateTexts: [home, cafe, neighbour, office, pixel, fritz, phones, mouse, phone, k380, jbl, unnamed].map(x => x.name)

    // bluetooth@1's state. st: main | idle | code | type | pin | connecting
    // | failed | off | air (the pairing's found devices for code, type,
    // pin and failed; pair(st) is pairing@1's).
    function bt(st) {
        switch (st) {
        case "idle":
        case "connecting":
            return btScenario(st);
        case "code":
            return Object.assign(btScenario("main"), {
                found: [jbl, k380]
            });
        case "type":
        case "pin":
        case "failed":
            return Object.assign(btScenario("main"), {
                found: [k380]
            });
        case "off":
        case "air":
            return Object.assign(btScenario("main"), {
                enabled: false
            });
        }
        return btScenario("main");
    }
    // pairing@1's `pairing` for bt(st)'s boards, null without one.
    function pair(st) {
        const names = {
            code: "confirm",
            type: "display",
            pin: "pin",
            failed: "failed"
        };
        const n = names[st];
        return n ? JSON.parse(JSON.stringify(PairingFakes.scenarios[n].state.pairing)) : null;
    }

    // radios@1 as a frame has it: a radio is blocked while it is off.
    function radios(airplane: bool, net: var, bt: var): var {
        const radio = on => ({
                    present: true,
                    soft: !on,
                    hard: false
                });
        return {
            rfkill: true,
            wifi: radio(net.enabled),
            bluetooth: radio(bt.enabled),
            airplane: airplane
        };
    }

    readonly property var power: ({
            present: true,
            glyph: "battery_4_bar",
            level: "normal",
            upower: true,
            percent: 64,
            charge: "discharging",
            onBattery: true,
            timeLeftS: 9000,
            rateW: 8.2,
            profile: "balanced",
            profiles: ["performance", "balanced", "power-saver"],
            degraded: null,
            low: 15,
            critical: 5
        })
    readonly property var noBattery: ({
            present: false
        })
}
