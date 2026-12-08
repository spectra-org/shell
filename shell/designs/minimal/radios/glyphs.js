.pragma library

// The radios' glyphs (166 NW3): Wi-Fi by signal in five steps.
var BARS = ["signal_wifi_0_bar", "network_wifi_1_bar", "network_wifi_2_bar", "network_wifi_3_bar", "signal_wifi_4_bar"];

function wifiBars(signal) {
    return BARS[Math.max(0, Math.min(4, Math.round(signal * 4)))];
}

// The bar's Wi-Fi slot: {glyph, tone ("status"|"limited"|"quiet"), pulse}.
// Airplane mode with Wi-Fi off shows the plane; wired, the LAN glyph.
function wifi(net, airplane) {
    if (airplane && !net.enabled)
        return {
            glyph: "flight",
            tone: "status",
            pulse: false
        };
    if (net.wired && !net.current)
        return {
            glyph: "lan",
            tone: "status",
            pulse: false
        };
    if (!net.enabled)
        return {
            glyph: "signal_wifi_off",
            tone: "quiet",
            pulse: false
        };
    var c = net.current;
    if (!c)
        return {
            glyph: BARS[0],
            tone: "quiet",
            pulse: false
        };
    if (c.connecting)
        return {
            glyph: BARS[3],
            tone: "status",
            pulse: true
        };
    var limited = net.connectivity === "limited" || net.connectivity === "portal";
    return {
        glyph: wifiBars(c.signal),
        tone: limited ? "limited" : "status",
        pulse: false
    };
}

// The bar's Bluetooth slot: null when hidden (off, airplane mode).
function bluetooth(bt) {
    if (!bt.present || !bt.enabled)
        return null;
    var on = bt.paired.some(function (d) {
        return d.connected;
    });
    return {
        glyph: on ? "bluetooth_connected" : "bluetooth",
        tone: on ? "status" : "idle",
        pulse: false
    };
}
