pragma Singleton

import Quickshell
import QtQuick

// Fake rooms for the home pages, shaped like the home service's
// HomeInfo (spectra-org/home/crates/home-core/src/model/state.rs). Today: the
// user's room as HA reports it (LumeHub on, its ESP32 twin off, the
// LumeHub Scene select); later: + Desk lamp (colour temperature), Ceiling
// off, thermometer 21.4°, humidity 48 %, PC plug 182 W, thermostat.
//   info(later, opts): opts.look ("chip" | "glyph"), opts.icon, opts.widget ("compact"
//   | "full"), opts.place, opts.position
Singleton {
    id: root

    function ent(id, kind, name, state, extra) {
        return Object.assign({
            id: id,
            kind: kind,
            name: name,
            state: state,
            available: true,
            pinned: false,
            value: null,
            unit: null,
            brightness: null,
            dimmable: false,
            color: null,
            colorable: false,
            kelvin: null,
            temperable: false,
            kelvin_min: null,
            kelvin_max: null,
            effect: null,
            effects: [],
            options: [],
            target: null,
            step: null,
            min: null,
            max: null,
            action: null
        }, extra ?? {});
    }

    // The LumeHub as HA reports it: on at 3 %, orange, no
    // effect, the effect list capitalised; its ESP32 twin off (all
    // capabilities kept); the scene select with HA's empty option.
    readonly property var lumehub: ent("light.lumehub_lumehub", "light", "LumeHub", "on", {
        brightness: 3,
        dimmable: true,
        color: "#ff7c04",
        colorable: true,
        effects: ["Aurora", "Breathing", "Comet", "Deep Ocean", "Fire", "Fireworks", "Lava", "Matrix", "Meteor", "Party", "Rainbow", "Sparkle", "Strobe", "Sunset", "Twinkle"]
    })
    readonly property var esp32: ent("light.lumehub_esp32_lumehub_esp32", "light", "LumeHub ESP32", "off", {
        dimmable: true,
        colorable: true,
        effects: ["aurora", "breathing", "comet", "rainbow", "twinkle"]
    })
    readonly property var desk: ent("light.desk_lamp", "light", "Desk lamp", "on", {
        brightness: 45,
        dimmable: true,
        kelvin: 2700,
        temperable: true,
        kelvin_min: 2200,
        kelvin_max: 6500
    })
    readonly property var ceiling: ent("light.ceiling", "light", "Ceiling", "off", {
        dimmable: true
    })
    readonly property var scene: ent("select.lumehub_scene", "select", "LumeHub Scene", "default", {
        options: ["", "Cool", "TV", "default"]
    })
    readonly property var thermostat: ent("climate.office", "climate", "Thermostat", "heat", {
        value: 21.4,
        unit: "°C",
        target: 21.5,
        step: 0.5,
        min: 7,
        max: 30,
        action: "heating",
        options: ["heat", "auto", "off"]
    })
    readonly property var temp: ent("sensor.office_temperature", "temperature", "Temperature", "21.4", {
        value: 21.4,
        unit: "°C"
    })
    readonly property var hum: ent("sensor.office_humidity", "humidity", "Humidity", "48", {
        value: 48,
        unit: "%"
    })
    readonly property var power: ent("sensor.pc_plug_power", "power", "PC", "182", {
        value: 182,
        unit: "W"
    })
    readonly property var energy: ent("sensor.pc_plug_energy", "energy", "PC energy", "1.9", {
        value: 1.9,
        unit: "kWh"
    })

    // The rest of the house, as the HomeOverview mockup.
    function fact(e) {
        return {
            entity: e.id,
            value: e.value,
            unit: e.unit
        };
    }
    function room(id, name, icon, entities) {
        const lights = entities.filter(e => e.kind === "light");
        const t = entities.find(e => e.kind === "temperature");
        const h = entities.find(e => e.kind === "humidity");
        return {
            area: {
                id: id,
                name: name,
                icon: icon
            },
            here: false,
            link: "https://home.example.org/config/areas/area/" + id,
            entities: entities,
            facts: {
                temperature: t ? fact(t) : null,
                humidity: h ? fact(h) : null,
                power: null
            },
            lights: lights.length,
            lights_on: lights.filter(l => l.state === "on").length
        };
    }
    readonly property var others: [room("living_room", "Living room", "mdi:sofa", [ent("climate.living", "climate", "Thermostat", "heat", {
                value: 21.8,
                unit: "°C",
                target: 22,
                step: 0.5,
                min: 7,
                max: 30,
                action: "heating",
                options: ["heat", "auto", "off"]
            }), ent("sensor.living_temp", "temperature", "Temperature", "21.8", {
                value: 21.8,
                unit: "°C"
            }), ent("sensor.living_hum", "humidity", "Humidity", "52", {
                value: 52,
                unit: "%"
            }), ent("light.floor_lamp", "light", "Floor lamp", "on", {
                brightness: 60,
                dimmable: true,
                kelvin: 2700,
                temperable: true,
                kelvin_min: 2200,
                kelvin_max: 6500
            }), ent("light.tv_backlight", "light", "TV backlight", "on", {
                brightness: 80,
                dimmable: true,
                colorable: true,
                color: "#c6a0f6",
                effect: "Rainbow",
                effects: ["None", "Rainbow", "Breathing"]
            }), ent("light.living_ceiling", "light", "Ceiling", "off", {
                dimmable: true
            }), ent("scene.living_movie", "scene", "Movie", "2026-11-21T20:00:00"), ent("scene.living_reading", "scene", "Reading", "2026-11-21T20:00:00"), ent("switch.tv_plug", "switch", "TV plug", "on", {
                power: 64
            })]), room("bedroom", "Bedroom", null, [ent("sensor.bed_temp", "temperature", "Temperature", "19.6", {
                value: 19.6,
                unit: "°C"
            }), ent("light.bed_left", "light", "Bedside left", "off", {
                dimmable: true
            }), ent("light.bed_right", "light", "Bedside right", "off", {
                dimmable: true
            }), ent("cover.blinds", "cover", "Blinds", "open")]), room("kitchen", "Kitchen", "mdi:stove", [ent("light.kitchen", "light", "Kitchen", "on", {
                brightness: 100,
                dimmable: true
            }), ent("light.counter", "light", "Counter", "off"), ent("switch.coffee", "switch", "Coffee machine", "off", {
                power: 0
            })]), room("bathroom", "Bathroom", "mdi:shower", [ent("sensor.bath_temp", "temperature", "Temperature", "23.4", {
                value: 23.4,
                unit: "°C"
            }), ent("sensor.bath_hum", "humidity", "Humidity", "71", {
                value: 71,
                unit: "%"
            })]), room("outside", "Outside", "mdi:flower", [ent("sensor.outdoor_temperature", "temperature", "Outdoor", "8.2", {
                value: 8.2,
                unit: "°C"
            }), ent("light.path", "light", "Path lights", "on", {
                brightness: 40,
                dimmable: true,
                kelvin: 2700
            }), ent("light.terrace", "light", "Terrace lights", "off")]), room("storage", "Basement storage room", null, [ent("light.storage", "light", "Ceiling light", "off")])]

    function info(later, opts) {
        const o = opts ?? {};
        const lights = later ? [lumehub, esp32, desk, ceiling] : [lumehub, esp32];
        const entities = later ? [thermostat, temp, hum, power, energy].concat(lights, [scene]) : lights.concat([scene]);
        const base = {
            enable: true,
            status: "ok",
            error: null,
            host: "home.example.org",
            version: "2026.11.2",
            link: "https://home.example.org/config/areas/area/office",
            area: {
                id: "office",
                name: o.hereName ?? "Office",
                icon: "mdi:desk"
            },
            areas: [
                {
                    id: "office",
                    name: "Office"
                }
            ],
            entities: entities,
            facts: later ? {
                temperature: {
                    entity: temp.id,
                    value: 21.4,
                    unit: "°C"
                },
                humidity: {
                    entity: hum.id,
                    value: 48,
                    unit: "%"
                },
                power: {
                    entity: power.id,
                    value: 182,
                    unit: "W"
                }
            } : {
                temperature: null,
                humidity: null,
                power: null
            },
            lights: lights.length,
            lights_on: lights.filter(l => l.state === "on").length,
            bar: {
                look: o.look ?? "chip",
                open: "hover",
                icon: o.icon ?? "home"
            },
            widget: {
                enable: true,
                monitor: "main",
                position: o.position ?? "bottom-right",
                size: 360,
                follow: "covered",
                follow_monitors: [],
                place: o.place ?? "float",
                dock: "panel",
                look: o.widget ?? "compact"
            },
            hidden: false,
            overview: {
                place: o.overview ?? "panel"
            }
        };
        const here = {
            area: base.area,
            here: true,
            link: base.link,
            entities: base.entities,
            facts: base.facts,
            lights: base.lights,
            lights_on: base.lights_on
        };
        base.rooms = o.alone ? [] : [here].concat(others);
        const all = base.rooms.length > 0 ? base.rooms : [here];
        const on = all.reduce((n, r) => n + r.lights_on, 0);
        base.house = {
            people: [
                {
                    id: "person.alice",
                    name: "Alice",
                    state: "home",
                    home: true
                },
                {
                    id: "person.anna",
                    name: "Anna",
                    state: "not_home",
                    home: false
                }
            ],
            scenes: [ent("scene.movie", "scene", "Movie", "x"), ent("scene.evening", "scene", "Evening", "x"), ent("scene.good_night", "scene", "Good night", "x"), ent("scene.away", "scene", "Away", "x")],
            power: later ? {
                entity: "sensor.house_power",
                value: 412,
                unit: "W"
            } : null,
            lights: all.reduce((n, r) => n + r.lights, 0),
            lights_on: on,
            rooms_lit: all.filter(r => r.lights_on > 0).length
        };
        base.dashboards = dashboards();
        return base;
    }

    // HA's dashboards as the service sends
    // them, shaped like the user's (Garden: masonry, tiles, headings, two
    // mushroom template cards as HA rendered them, a chips card we don't
    // render; Music: one section, media-control on an idle player without
    // a cover, two mini players off, a mushroom select).
    function card(kind, entity, extra) {
        return Object.assign({
            kind: kind,
            entity: entity,
            name: null,
            icon: null,
            text: null,
            card_type: null,
            wide: false,
            features: [],
            secondary: null,
            color: null,
            badge: null,
            badge_color: null,
            tap: null,
            url: null,
            columns: 0
        }, extra ?? {});
    }
    function player(id, name, state, media) {
        return ent(id, "media_player", name, state, {
            media: Object.assign({
                title: null,
                artist: null,
                album: null,
                app: null,
                picture: null,
                volume: null,
                muted: false,
                can_pause: true,
                can_next: true,
                can_previous: true,
                can_volume: true,
                can_power: true
            }, media)
        });
    }
    function dashboards() {
        const garden = {
            id: "dashboard-garden",
            title: "Garden",
            icon: "mdi:flower",
            link: "https://home.example.org/dashboard-garden",
            views: [
                {
                    title: "Garden",
                    icon: null,
                    layout: "masonry",
                    link: "https://home.example.org/dashboard-garden/garden",
                    max_columns: null,
                    sections: [
                        {
                            title: "Irrigation",
                            icon: "mdi:sprinkler",
                            span: 1,
                            cards: [card("tile", "switch.lawn_valve", {
                                    name: "Lawn valve",
                                    icon: "mdi:water"
                                }), card("tile", "switch.beds_valve", {
                                    icon: "mdi:water"
                                }), card("tile", "switch.hedge_drip", {
                                    icon: "mdi:water"
                                }), card("tile", "sensor.soil_lawn", {
                                    icon: "mdi:grass"
                                }), card("tile", "sensor.soil_beds", {
                                    icon: "mdi:sprout"
                                })]
                        },
                        {
                            title: "Lights",
                            icon: null,
                            span: 1,
                            cards: [card("tile", "light.path", {
                                    wide: true,
                                    features: ["light-brightness"]
                                }), card("tile", "light.terrace"), card("template", null, {
                                    name: "Sun",
                                    secondary: "Sets at 16:21",
                                    icon: "mdi:weather-sunset",
                                    color: "amber"
                                })]
                        },
                        {
                            title: "Weather",
                            icon: null,
                            span: 1,
                            cards: [card("tile", "sensor.outdoor_temperature"), card("template", "weather.home", {
                                    name: "Rain later",
                                    secondary: "8 °C · 70 % from 18:00",
                                    icon: "mdi:weather-rainy",
                                    color: "blue",
                                    badge: "mdi:alert",
                                    badge_color: "orange"
                                }), card("unsupported", null, {
                                    card_type: "custom:mushroom-chips-card"
                                })]
                        }
                    ]
                }
            ],
            entities: [ent("switch.lawn_valve", "switch", "Lawn valve", "on"), ent("switch.beds_valve", "switch", "Beds valve", "off"), ent("switch.hedge_drip", "switch", "Hedge drip", "off"), ent("sensor.soil_lawn", "other", "Soil · lawn", "34", {
                    value: 34,
                    unit: "%"
                }), ent("sensor.soil_beds", "other", "Soil · beds", "41", {
                    value: 41,
                    unit: "%"
                }), ent("light.path", "light", "Path lights", "on", {
                    brightness: 40,
                    dimmable: true,
                    kelvin: 2700
                }), ent("light.terrace", "light", "Terrace lights", "off"), ent("sensor.outdoor_temperature", "temperature", "Outdoor", "8.2", {
                    value: 8.2,
                    unit: "°C"
                }), ent("weather.home", "other", "Home", "cloudy")]
        };
        const music = {
            id: "music",
            title: "Music",
            icon: "mdi:music",
            link: "https://home.example.org/music",
            views: [
                {
                    title: "Music",
                    icon: null,
                    layout: "sections",
                    link: "https://home.example.org/music/0",
                    max_columns: null,
                    sections: [
                        {
                            title: null,
                            icon: null,
                            span: 1,
                            cards: [card("media", "media_player.music_pi", {
                                    wide: true
                                }), card("media", "media_player.living_room"), card("media", "media_player.dining_room"), card("select", "select.music_pi_routing", {
                                    name: "Music-Pi Routing"
                                })]
                        }
                    ]
                }
            ],
            entities: [player("media_player.music_pi", "Music Pi", "idle", {
                    volume: 85
                }), player("media_player.living_room", "Living room", "off", {}), player("media_player.dining_room", "Dining room", "off", {}), ent("select.music_pi_routing", "select", "Music-Pi Routing", "Dining room", {
                    options: ["Living room", "Dining room", "Both"]
                })]
        };
        const playing = {
            id: "music-playing",
            title: "Music (playing)",
            icon: "mdi:music",
            link: "https://home.example.org/music",
            views: [
                {
                    title: "Music",
                    icon: null,
                    layout: "sections",
                    link: "https://home.example.org/music/0",
                    max_columns: null,
                    sections: [
                        {
                            title: "Living room",
                            icon: null,
                            span: 1,
                            cards: [card("media", "media_player.music_pi", {
                                    wide: true
                                }), card("media", "media_player.living_room"), card("media", "media_player.dining_room"), card("select", "select.music_pi_routing", {
                                    name: "Music-Pi Routing"
                                })]
                        },
                        {
                            title: "Garden",
                            icon: "mdi:flower",
                            span: 1,
                            cards: [card("template", "switch.lawn_valve", {
                                    name: "Lawn",
                                    secondary: "Watering · 12 min left",
                                    icon: "mdi:sprinkler",
                                    color: "green",
                                    tap: "toggle",
                                    columns: 6
                                }), card("template", null, {
                                    name: "Rain",
                                    secondary: "None today",
                                    icon: "mdi:weather-cloudy",
                                    color: "disabled",
                                    columns: 6
                                }), card("unsupported", null, {
                                    card_type: "custom:apexcharts-card",
                                    columns: 12
                                })]
                        }
                    ]
                }
            ],
            entities: [player("media_player.music_pi", "Music Pi", "playing", {
                    title: "Maria También",
                    artist: "Khruangbin",
                    album: "Con Todo El Mundo",
                    app: "Spotify",
                    volume: 85
                }), player("media_player.living_room", "Living room", "playing", {
                    title: "Maria También",
                    artist: "Khruangbin",
                    volume: 40
                }), player("media_player.dining_room", "Dining room", "off", {}), ent("select.music_pi_routing", "select", "Music-Pi Routing", "Dining room", {
                    options: ["Living room", "Dining room", "Both"]
                }), ent("switch.lawn_valve", "switch", "Lawn valve", "on")]
        };
        return [garden, music, playing];
    }
}
