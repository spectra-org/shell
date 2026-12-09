pragma Singleton

import QtQuick

// A made-up phone as state.phone (170): "Pixel 8" with two commands, in
// the states of the mockup (Phone.dc.html): ok, low, charging, away,
// pairing, msg (3 unread). Gallery only.
QtObject {
    // The fixed "now" the pages pass, so "last seen 12 min ago" stays.
    readonly property real now: 2000000000000

    function device(state: string): var {
        const away = state === "away";
        return {
            id: "a1b2c3d4",
            name: "Pixel 8",
            kind: "phone",
            reachable: !away,
            paired: true,
            pairing: "none",
            last_seen_ms: away ? now - 12 * 60000 : 0,
            battery: {
                charge: state === "low" ? 14 : state === "charging" ? 58 : 72,
                charging: state === "charging"
            },
            network: away ? null : {
                kind: "5G",
                strength: 4
            },
            commands: [
                {
                    key: "silence",
                    name: "Silence phone"
                },
                {
                    key: "hotspot",
                    name: "Start hotspot"
                }
            ],
            unread: state === "msg" ? 3 : 0,
            key: "",
            can: {
                ping: !away,
                ring: !away,
                share: !away,
                sms: !away,
                commands: !away
            }
        };
    }

    // state.phone in `state`: "ok" | "low" | "charging" | "away" | "pairing"
    // (the phone in reach and a tablet asking) | "msg" | "none" (nothing paired).
    function info(state: string): var {
        const devices = state === "none" ? [] : [device(state)];
        if (state === "pairing")
            devices.push({
                id: "e5f6",
                name: "Galaxy Tab S9",
                kind: "tablet",
                reachable: true,
                paired: false,
                pairing: "incoming",
                last_seen_ms: 0,
                battery: null,
                network: null,
                commands: [],
                unread: 0,
                key: "4F2A91C7",
                can: {}
            });
        return {
            enable: true,
            available: true,
            device: "",
            devices: devices
        };
    }
}
