pragma Singleton

import QtQuick

// Made-up devices as state.connect (170, 175), the mockup's
// (Connect.dc.html): Pixel 8 (phone, 5G, two commands), Galaxy Tab
// (tablet), Work laptop (laptop, charging), Living room TV (tv, away, no
// battery). The Pixel is named by `[connect] devices`, the rest come by
// "*". Gallery only.
QtObject {
    // The fixed "now" the pages pass, so "last seen 12 min ago" stays.
    readonly property real now: 2000000000000

    function can(on: bool, sms: bool): var {
        return {
            ping: on,
            ring: on,
            share: on,
            sms: on && sms,
            commands: on
        };
    }

    // A paired device; o: {reach, charge (null: no battery), charging, unread, kind, name, id, net, ago}.
    function paired(o: var): var {
        const reach = o.reach !== false;
        const sms = o.kind === "phone";
        return {
            id: o.id,
            name: o.name,
            kind: o.kind,
            reachable: reach,
            paired: true,
            listed: o.listed !== false,
            named: o.named === true,
            pairing: "none",
            last_seen_ms: reach ? 0 : now - (o.ago ?? 12) * 60000,
            battery: reach && o.charge !== null ? {
                charge: o.charge,
                charging: o.charging === true
            } : null,
            last_charge: !reach ? o.charge : null,
            network: reach && o.net ? {
                kind: o.net,
                strength: 4
            } : null,
            commands: o.kind === "phone" ? [
                {
                    key: "silence",
                    name: "Silence phone"
                },
                {
                    key: "hotspot",
                    name: "Start hotspot"
                }
            ] : [],
            unread: o.unread ?? 0,
            key: "4F2A91C7",
            can: can(reach, sms),
            has: can(true, sms)
        };
    }

    function pixel(o: var): var {
        return paired(Object.assign({
            id: "a1b2c3d4",
            name: "Pixel 8",
            kind: "phone",
            charge: 72,
            net: "5G",
            named: true
        }, o ?? {}));
    }
    function tab(o: var): var {
        return paired(Object.assign({
            id: "b2c3",
            name: "Galaxy Tab",
            kind: "tablet",
            charge: 64
        }, o ?? {}));
    }
    function work(o: var): var {
        return paired(Object.assign({
            id: "c3d4",
            name: "Work laptop",
            kind: "laptop",
            charge: 58,
            charging: true
        }, o ?? {}));
    }
    function tv(o: var): var {
        return paired(Object.assign({
            id: "d4e5",
            name: "Living room TV",
            kind: "tv",
            charge: null,
            reach: false,
            ago: 60 * 20
        }, o ?? {}));
    }

    // A device in reach, not paired; `pairing` none | requested | incoming.
    function stranger(id: string, name: string, kind: string, pairing: string): var {
        return {
            id: id,
            name: name,
            kind: kind,
            reachable: true,
            paired: false,
            listed: false,
            pairing: pairing,
            last_seen_ms: 0,
            battery: null,
            last_charge: null,
            network: null,
            commands: [],
            unread: 0,
            key: pairing === "none" ? "" : "4F2A91C7",
            can: {},
            has: {}
        };
    }

    // state.connect in `state`:
    //   one       the Pixel alone, in reach
    //   three     Pixel, Tab, laptop in reach, the TV away
    //   low       three, the Tab at 14 %
    //   unread    three, 3 unread on the Pixel
    //   ask       Pixel and laptop, a new tablet asks to pair
    //   laptop    only the laptop in reach (charging), the rest away
    //   away      all paired, none in reach
    //   hide      three with `away = "hide"`
    //   more      four in reach and the TV, `max_rows = 3`
    //   unpaired  nothing paired, two in reach
    //   new       nothing paired, a new phone asks
    //   requested nothing paired, we asked the Pixel 9
    function info(state: string): var {
        let ds = [];
        let extra = {};
        switch (state) {
        case "one":
            ds = [pixel()];
            break;
        case "three":
        case "hide":
            ds = [pixel(), tab(), work(), tv()];
            if (state === "hide")
                extra.away = "hide";
            break;
        case "low":
            ds = [pixel(), tab({
                    charge: 14
                }), work(), tv()];
            break;
        case "unread":
            ds = [pixel({
                    unread: 3
                }), tab(), work(), tv()];
            break;
        case "ask":
            ds = [pixel(), work(), tab({
                    reach: false,
                    ago: 120
                }), stranger("e5f6", "Galaxy Tab S9", "tablet", "incoming")];
            break;
        case "laptop":
            ds = [work(), pixel({
                    reach: false
                }), tab({
                    reach: false,
                    ago: 120
                }), tv()];
            break;
        case "away":
            ds = [pixel({
                    reach: false
                }), tab({
                    reach: false,
                    ago: 120
                }), tv()];
            break;
        case "more":
            ds = [pixel(), tab(), work(), paired({
                    id: "f6",
                    name: "Desktop",
                    kind: "desktop",
                    charge: null
                }), tv()];
            extra.max_rows = 3;
            break;
        case "unpaired":
        case "new":
        case "requested":
            ds = [stranger("p9", "Pixel 9", "phone", state === "new" ? "incoming" : state === "requested" ? "requested" : "none"), stranger("e5f6", "Galaxy Tab S9", "tablet", "none")];
            break;
        }
        return Object.assign({
            enable: true,
            available: true,
            look: "devices",
            away: "show",
            max_rows: 6,
            devices: ds
        }, extra);
    }

    // `info(state)` with the bar's look `main` (CE1).
    function main(state: string): var {
        return Object.assign(info(state), {
            look: "main"
        });
    }
}
