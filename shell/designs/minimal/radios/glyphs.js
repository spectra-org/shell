.pragma library

// The radios' glyphs (166 NW3, 177 RA2): Wi-Fi by signal in five steps
// for the popout's rows (the bar's Wi-Fi item is the network node's,
// nodes/network/item.js). A radio that is off keeps its slot, dimmed, so
// its popout (and its switch) stays one hover away.
var BARS = ["signal_wifi_0_bar", "network_wifi_1_bar", "network_wifi_2_bar", "network_wifi_3_bar", "signal_wifi_4_bar"];

function wifiBars(signal) {
    return BARS[Math.max(0, Math.min(4, Math.round(signal * 4)))];
}

// The bar's Bluetooth slot: null only without an adapter; off, dimmed.
function bluetooth(bt) {
    if (!bt.present)
        return null;
    if (!bt.enabled)
        return {
            glyph: "bluetooth_disabled",
            tone: "quiet",
            pulse: false
        };
    var on = bt.paired.some(function (d) {
        return d.connected;
    });
    return {
        glyph: on ? "bluetooth_connected" : "bluetooth",
        tone: on ? "status" : "idle",
        pulse: false
    };
}

// The pill's slots in `icons` order: a glyph without its hardware (no
// Wi-Fi card, no adapter, no battery) takes no space; `hasWifi`,
// `hasBattery`: a node publishes that item.
function shown(icons, hasWifi, bt, hasBattery) {
    return icons.filter(function (i) {
        return i === "wifi" ? hasWifi : i === "bluetooth" ? bluetooth(bt) !== null : i === "battery" ? hasBattery : false;
    });
}

function bluetoothLabel(bt, airplane) {
    if (!bt.enabled)
        return airplane ? "Bluetooth, off by airplane mode" : "Bluetooth, off";
    var on = bt.paired.filter(function (d) {
        return d.connected;
    });
    return on.length > 0 ? "Bluetooth, " + on.map(function (d) {
        return d.name + (d.battery >= 0 ? " " + d.battery + " %" : "");
    }).join(", ") : "Bluetooth";
}

// The shared airplane block's subtitle: what it turned off, and which
// radio its own switch brought back.
function airplaneNote(on, wifiOn, btOn) {
    if (!on)
        return "Turns Wi-Fi and Bluetooth off";
    if (!wifiOn && !btOn)
        return "On · Wi-Fi and Bluetooth are off";
    if (wifiOn && btOn)
        return "On · Wi-Fi and Bluetooth back on";
    return "On · " + (wifiOn ? "Wi-Fi" : "Bluetooth") + " back on";
}
