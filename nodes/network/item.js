.pragma library

// The bar's Wi-Fi item (indicator@1) from network@1's state (166 NW3, 177
// RA2), pure so tools/radios-test checks it. Wi-Fi by signal in five steps;
// a radio that is off keeps its slot, dimmed, so its popout (and its
// switch) stays one hover away; airplane mode draws no glyph of its own.
var BARS = ["signal_wifi_0_bar", "network_wifi_1_bar", "network_wifi_2_bar", "network_wifi_3_bar", "signal_wifi_4_bar"];

function bars(signal) {
    return BARS[Math.max(0, Math.min(4, Math.round(signal * 4)))];
}

// {glyph, tone ("status"|"limited"|"quiet"), pulse}. Wired, the LAN
// glyph; off (by its switch or airplane mode), dimmed.
function wifi(net) {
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
        glyph: bars(c.signal),
        tone: limited ? "limited" : "status",
        pulse: false
    };
}

// The accessible name; `airplane`: Wi-Fi's rfkill soft block.
function label(net, airplane) {
    if (!net.enabled && !(net.wired && !net.current))
        return airplane ? "Wi-Fi, off by airplane mode" : "Wi-Fi, off";
    var c = net.current;
    return c ? "Wi-Fi, " + c.name + " " + Math.round(c.signal * 100) + " %" : net.wired ? "Wired" : "Wi-Fi, not connected";
}

var TONES = {
    status: "active",
    limited: "warn",
    quiet: "off"
};

// The node's items: the Wi-Fi item while a Wi-Fi device exists, else none.
function items(net, airplane) {
    if (!net.present)
        return [];
    var w = wifi(net);
    return [
        {
            id: "wifi",
            icon: w.glyph,
            outline: false,
            label: "",
            tooltip: label(net, airplane),
            badge: "",
            tone: TONES[w.tone] ?? "normal",
            busy: w.pulse,
            level: null,
            levelIcon: "",
            choices: [],
            popout: "network-popout",
            actions: {
                primary: "popout",
                secondary: "",
                scroll: ""
            }
        }
    ];
}
