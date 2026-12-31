.pragma library
.import "../nodes/audio/item.js" as AudioItem
.import "../nodes/network/item.js" as NetItem
.import "../nodes/bluetooth/item.js" as BtItem

// indicator@1 items for gallery pages, made by the nodes' own item code
// from fake contract states (the nodes themselves need PipeWire and
// NetworkManager). Gallery only.

// audio@1's state from the pages' fake outputs [{id, kind, label, active}].
function audioState(ready, volume, muted, outputs) {
    const outs = outputs ?? [];
    const active = outs.find(o => o.active);
    return {
        sinks: outs.map(o => ({
                    id: o.id,
                    name: "out-" + o.id,
                    label: o.label,
                    form: o.kind
                })),
        sources: [],
        defaultSink: active ? active.id : null,
        defaultSource: null,
        output: {
            ready: ready,
            volume: ready ? volume : 0,
            muted: ready && muted
        },
        input: {
            ready: false,
            volume: 0,
            muted: false
        },
        streams: []
    };
}

// The audio item with `node`, as BarIndicator takes it.
function audioItem(ready, volume, muted, outputs) {
    return Object.assign({
        node: "audio"
    }, AudioItem.item(audioState(ready, volume, muted, outputs), {}));
}

// indicator@1's whole state: the audio item, and the Wi-Fi and Bluetooth
// items from network@1 and bluetooth@1 states (null: none).
function indicators(ready, volume, muted, outputs, net, airplane, bt) {
    const s = {
        audio: {
            items: [AudioItem.item(audioState(ready, volume, muted, outputs), {})]
        }
    };
    if (net)
        s.network = {
            items: NetItem.items(net, airplane ?? false)
        };
    if (bt)
        s.bluetooth = {
            items: BtItem.items(bt, airplane ?? false)
        };
    return s;
}

// Only the radios' items (the status pill): Wi-Fi, and Bluetooth from a
// bluetooth@1 state (null: none).
function wifi(net, airplane, bt) {
    const s = {
        network: {
            items: NetItem.items(net, airplane ?? false)
        }
    };
    if (bt)
        s.bluetooth = {
            items: BtItem.items(bt, airplane ?? false)
        };
    return s;
}

// The mixer's audio@1 state: outputs and inputs [{id, kind, label, active}],
// the mic ready when there are inputs.
function mixerState(volume, muted, outputs, inputs, mic, micMuted) {
    const s = audioState(true, volume, muted, outputs);
    const ins = inputs ?? [];
    const active = ins.find(o => o.active);
    s.sources = ins.map(o => ({
                id: o.id,
                name: "in-" + o.id,
                label: o.label,
                form: o.kind
            }));
    s.defaultSource = active ? active.id : null;
    s.input = {
        ready: ins.length > 0,
        volume: ins.length > 0 ? mic : 0,
        muted: ins.length > 0 && micMuted
    };
    return s;
}

// The power node's battery item as the bar gets it (the node is Rust, so
// its rules are not run here); `b`: {icon, percent, words, tone, charge}.
function batteryItem(b) {
    return {
        id: "battery",
        node: "power",
        icon: b.icon,
        outline: false,
        label: b.percent + "%",
        tooltip: b.words,
        badge: "",
        tone: b.tone ?? "normal",
        charge: b.charge ?? "none",
        busy: false,
        level: null,
        levelIcon: "",
        choices: [],
        popout: "power-popout",
        actions: {
            primary: "popout",
            secondary: "",
            scroll: ""
        }
    };
}

// `state` (indicator@1) with the battery item of a power@1 state (none
// without a battery).
function withBattery(state, power) {
    if (!(power?.present ?? false))
        return state;
    return Object.assign({
        power: {
            items: [batteryItem({
                    icon: "battery_4_bar",
                    percent: power.percent,
                    words: "Battery " + power.percent + "%"
                })]
        }
    }, state);
}
