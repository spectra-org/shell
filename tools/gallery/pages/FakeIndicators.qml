pragma Singleton

import Quickshell
import QtQuick
import "../shell/contracts/fakes/indicator.js" as IndicatorFakes
import "../nodes/audio/item.js" as AudioItem
import "../nodes/network/item.js" as NetItem
import "../nodes/bluetooth/item.js" as BtItem

// indicator@1 for the gallery, pinned or given to a Case: the items the
// audio, network and bluetooth nodes' own item code makes from fake states
// (the nodes need PipeWire, NetworkManager and BlueZ), the weather and
// battery items of the contract's fakes (those nodes are Rust).
Singleton {
    id: root

    readonly property var speakers: [
        {
            id: 1,
            kind: "speaker",
            label: "Speakers",
            active: true
        }
    ]

    // audio@1's state: outputs and inputs [{id, kind, label, active}]; the
    // mic is ready when there are inputs.
    function audio(volume: real, muted: bool, outputs: var, inputs: var, mic: var, micMuted: var, ready: var): var {
        const named = (list, prefix) => (list ?? []).map(o => ({
                        id: o.id,
                        name: prefix + o.id,
                        label: o.label,
                        form: o.kind
                    }));
        const active = list => (list ?? []).find(o => o.active)?.id ?? null;
        const on = ready ?? true;
        const input = (inputs ?? []).length > 0;
        return {
            sinks: named(outputs, "out-"),
            sources: named(inputs, "in-"),
            defaultSink: active(outputs),
            defaultSource: active(inputs),
            output: {
                ready: on,
                volume: on ? volume : 0,
                muted: on && muted
            },
            input: {
                ready: input,
                volume: input ? mic : 0,
                muted: input && micMuted
            },
            streams: []
        };
    }

    // One item as BarIndicator takes it, with its provider.
    function audioItem(volume: real, muted: bool, outputs: var, ready: var): var {
        return Object.assign({
            node: "audio"
        }, AudioItem.item(audio(volume, muted, outputs, [], 0, false, ready), {}));
    }

    // The contract's battery item with `over` laid over it.
    function batteryItem(over: var): var {
        return Object.assign({
            node: "power"
        }, IndicatorFakes.scenarios.battery.state.items[0], over);
    }

    function audioState(volume: real, muted: bool, outputs: var): var {
        return {
            audio: {
                items: [AudioItem.item(audio(volume, muted, outputs ?? speakers, [], 0, false), {})]
            }
        };
    }

    // The Wi-Fi item of a network@1 state, the Bluetooth one of a
    // bluetooth@1 state (null: none).
    function radios(net: var, airplane: bool, bt: var): var {
        const s = {
            network: {
                items: NetItem.items(net, airplane)
            }
        };
        if (bt)
            s.bluetooth = {
                items: BtItem.items(bt, airplane)
            };
        return s;
    }

    // The battery item while a power@1 state has one.
    function battery(power: var): var {
        return (power?.present ?? false) ? {
            power: IndicatorFakes.scenarios.battery.state
        } : {};
    }

    // The volume and the weather, as a bar with the weather entry has them.
    function withWeather(volume: real, muted: bool): var {
        return Object.assign({
            weather: IndicatorFakes.scenarios.weather.state
        }, audioState(volume, muted));
    }
}
