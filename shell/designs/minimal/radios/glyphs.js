.pragma library

// The radios' glyphs (166 NW3, 177 RA2): Wi-Fi by signal in five steps
// for the popout's rows, a glyph per Bluetooth device. The bar's items are
// the nodes' (nodes/network/item.js, nodes/bluetooth/item.js).
var BARS = ["signal_wifi_0_bar", "network_wifi_1_bar", "network_wifi_2_bar", "network_wifi_3_bar", "signal_wifi_4_bar"];

function wifiBars(signal) {
    return BARS[Math.max(0, Math.min(4, Math.round(signal * 4)))];
}

// A Material Symbols glyph for BlueZ's icon name of a device.
function device(icon) {
    if (icon.indexOf("headphone") >= 0 || icon.indexOf("headset") >= 0)
        return "headphones";
    if (icon.indexOf("mouse") >= 0)
        return "mouse";
    if (icon.indexOf("keyboard") >= 0)
        return "keyboard";
    if (icon.indexOf("phone") >= 0)
        return "smartphone";
    if (icon.indexOf("audio") >= 0)
        return "speaker";
    if (icon.indexOf("gaming") >= 0 || icon.indexOf("joystick") >= 0)
        return "sports_esports";
    if (icon.indexOf("computer") >= 0)
        return "computer";
    return "bluetooth";
}

// The pill's slots in `icons` order: a glyph without its hardware (no
// Wi-Fi card, no adapter, no battery) takes no space; `hasWifi`, `hasBt`,
// `hasBattery`: the network, bluetooth and power nodes publish their items.
function shown(icons, hasWifi, hasBt, hasBattery) {
    return icons.filter(function (i) {
        return i === "wifi" ? hasWifi : i === "bluetooth" ? hasBt : i === "battery" ? hasBattery : false;
    });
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
