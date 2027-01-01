pragma Singleton

import QtQuick
import "../shell/core"
import "../shell/contracts/fakes/tray.js" as TrayFakes

// Fake tray input for the gallery (no SystemTray, no D-Bus): tray@1 pinned
// to one of the contract's scenarios, their app icons (fake menus, tint
// strips) and simple SVG shapes. Gallery only.
QtObject {
    // A scenario's state: "groups", "icons" (test the tinting), "yours".
    function state(name) {
        return TrayFakes.scenarios[name].state;
    }
    // The app icon of item `key` in the "icons" or "yours" scenario
    // (contracts/tray/fakes/icons; "groups" has plain tiles).
    function icon(key) {
        for (const name of ["icons", "yours"]) {
            const item = TrayFakes.scenarios[name].state.items.find(i => i.key === key);
            if (item)
                return item.icon;
        }
        return "";
    }
    // Every tray@1 client shows `state`; null: back to none.
    function pin(state) {
        const next = Object.assign({}, Router.pinned);
        if (state)
            next["tray@1"] = state;
        else
            delete next["tray@1"];
        Router.pinned = next;
    }

    function svg(body) {
        return "data:image/svg+xml;utf8," + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32">' + body + '</svg>');
    }
    // Realistic-ish app icons (tinting must keep their detail): a password
    // manager (blue shield, white half inside, Bitwarden-like), WhatsApp-like
    // (green circle, white bubble), Teams-like (purple square, white T), a
    // red/blue split circle, a green check, a chat app
    // (filled rounded square, white bubble), a multi-colour one (four
    // quadrants and a white centre), a cloud (white cloud on a blue
    // circle), a dark line icon, red and green status dots.
    readonly property string chatIcon: icon("discord")
    readonly property string shieldIcon: icon("bitwarden")
    readonly property string greenIcon: icon("whatsapp")
    readonly property string teamsIcon: icon("teams")
    readonly property string redBlueIcon: icon("vpn")
    readonly property string checkIcon: icon("check")
    readonly property string signalIcon: icon("signal")
    readonly property string multiIcon: icon("chrome")
    readonly property string cloudIcon: icon("nextcloud")
    readonly property string lineIcon: icon("display")
    // A typical tray (tint "spread"): Element-like (green), Vesktop-like
    // (pink), Steam-like (dark, grey logo).
    readonly property string elementIcon: icon("element")
    readonly property string vesktopIcon: icon("vesktop")
    readonly property string steamIcon: icon("steam")
    function dot(c) {
        return svg('<circle cx="16" cy="16" r="10" fill="' + c + '"/>');
    }
}
