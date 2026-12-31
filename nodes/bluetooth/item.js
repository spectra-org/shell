.pragma library

// The bar's Bluetooth item (indicator@1) from bluetooth@1's state (166 BT1,
// 177 RA2), pure so tools/radios-test checks it. None without an adapter;
// off (its switch or airplane mode) keeps its slot, dimmed, so its popout
// (and its switch) stays one hover away; connected, the bar's status colour.

// {glyph, tone} or null without an adapter.
function look(bt) {
    if (!bt.present)
        return null;
    if (!bt.enabled)
        return {
            glyph: "bluetooth_disabled",
            tone: "off"
        };
    var on = bt.paired.some(function (d) {
        return d.connected;
    });
    return {
        glyph: on ? "bluetooth_connected" : "bluetooth",
        tone: on ? "active" : "normal"
    };
}

// The accessible name; `airplane`: airplane mode is on.
function label(bt, airplane) {
    if (!bt.enabled)
        return airplane ? "Bluetooth, off by airplane mode" : "Bluetooth, off";
    var on = bt.paired.filter(function (d) {
        return d.connected;
    });
    return on.length > 0 ? "Bluetooth, " + on.map(function (d) {
        return d.name + (d.battery >= 0 ? " " + d.battery + " %" : "");
    }).join(", ") : "Bluetooth";
}

// The node's items: the Bluetooth item while there is an adapter, else none.
function items(bt, airplane) {
    var l = look(bt);
    if (l === null)
        return [];
    return [
        {
            id: "bluetooth",
            icon: l.glyph,
            outline: false,
            label: "",
            tooltip: label(bt, airplane),
            badge: "",
            tone: l.tone,
            busy: false,
            level: null,
            levelIcon: "",
            choices: [],
            popout: "bluetooth-popout",
            actions: {
                primary: "popout",
                secondary: "",
                scroll: ""
            }
        }
    ];
}
