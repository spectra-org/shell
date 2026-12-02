pragma Singleton

import QtQuick
import Quickshell.Services.SystemTray

// Fake tray items for the gallery (no SystemTray, no D-Bus): app icons as SVG
// data URLs and items in the shape BarTray reads. `items`: icons that test
// the tinting; `yours`: a typical tray. Gallery only.
QtObject {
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
    readonly property string chatIcon: svg('<rect x="1" y="1" width="30" height="30" rx="8" fill="#5865f2"/><path d="M8 10a3 3 0 0 1 3-3h10a3 3 0 0 1 3 3v7a3 3 0 0 1-3 3h-6l-5 4v-4a3 3 0 0 1-2-3z" fill="#ffffff"/><circle cx="12.5" cy="13.5" r="1.6" fill="#5865f2"/><circle cx="19.5" cy="13.5" r="1.6" fill="#5865f2"/>')
    readonly property string shieldIcon: svg('<path d="M16 2l12 4v9c0 7-5 12-12 15C9 27 4 22 4 15V6z" fill="#175ddc"/><path d="M16 6l8 2.7V15c0 4.8-3.3 8.5-8 10.6z" fill="#ffffff"/>')
    readonly property string greenIcon: svg('<circle cx="16" cy="16" r="15" fill="#25d366"/><path d="M16 7a9 9 0 0 0-7.8 13.5L7 25l4.6-1.2A9 9 0 1 0 16 7z" fill="#ffffff"/><path d="M12.5 12c.3-.8 1.3-.9 1.6-.2l.8 1.8c.1.3 0 .7-.3.9l-.6.5c.6 1.3 1.6 2.3 2.9 2.9l.5-.6c.2-.3.6-.4.9-.3l1.8.8c.7.3.6 1.3-.2 1.6-2.9 1.1-8.3-4.3-7.4-7.4z" fill="#25d366"/>')
    readonly property string teamsIcon: svg('<rect x="1" y="3" width="30" height="26" rx="6" fill="#6264a7"/><rect x="5" y="8" width="14" height="16" rx="2" fill="#464775"/><path d="M8 11h8v2.5h-2.7V21h-2.6v-7.5H8z" fill="#ffffff"/><circle cx="24" cy="11" r="3" fill="#ffffff"/>')
    readonly property string redBlueIcon: svg('<path d="M16 2a14 14 0 0 0 0 28z" fill="#e01b24"/><path d="M16 2a14 14 0 0 1 0 28z" fill="#1c71d8"/><circle cx="16" cy="16" r="5" fill="#ffffff"/>')
    readonly property string checkIcon: svg('<path d="M5 17l7 7L27 8" fill="none" stroke="#2ec27e" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>')
    readonly property string signalIcon: svg('<circle cx="16" cy="16" r="15" fill="#3a76f0"/><path d="M16 8.5a7.5 7.5 0 0 0-6.6 11l-1 3.6 3.7-1A7.5 7.5 0 1 0 16 8.5z" fill="none" stroke="#ffffff" stroke-width="1.8"/>')
    readonly property string multiIcon: svg('<path d="M16 16V2a14 14 0 0 1 14 14z" fill="#ea4335"/><path d="M16 16h14a14 14 0 0 1-14 14z" fill="#fbbc05"/><path d="M16 16v14A14 14 0 0 1 2 16z" fill="#34a853"/><path d="M16 16H2A14 14 0 0 1 16 2z" fill="#4285f4"/><circle cx="16" cy="16" r="6" fill="#ffffff"/>')
    readonly property string cloudIcon: svg('<circle cx="16" cy="16" r="15" fill="#0082c9"/><path d="M10 21a4 4 0 0 1 0-8 5.5 5.5 0 0 1 10.5-1.5A4.5 4.5 0 0 1 22 21z" fill="#ffffff"/>')
    readonly property string lineIcon: svg('<rect x="4" y="6" width="24" height="18" rx="2" fill="none" stroke="#2e3440" stroke-width="2.5"/><path d="M10 28h12" stroke="#2e3440" stroke-width="2.5"/><circle cx="16" cy="15" r="3" fill="#bf616a"/>')
    // A typical tray (tint "spread"): Element-like (green), Vesktop-like
    // (pink), Steam-like (dark, grey logo).
    readonly property string elementIcon: svg('<circle cx="16" cy="16" r="15" fill="#0dbd8b"/><path d="M12 8a7 7 0 0 1 7 7M20 24a7 7 0 0 1-7-7M8 20a7 7 0 0 1 7-7M24 12a7 7 0 0 1-7 7" fill="none" stroke="#ffffff" stroke-width="2.6" stroke-linecap="round"/>')
    readonly property string vesktopIcon: svg('<rect x="1" y="1" width="30" height="30" rx="8" fill="#e47ddc"/><path d="M8 10a3 3 0 0 1 3-3h10a3 3 0 0 1 3 3v7a3 3 0 0 1-3 3h-6l-5 4v-4a3 3 0 0 1-2-3z" fill="#ffffff"/>')
    readonly property string steamIcon: svg('<circle cx="16" cy="16" r="15" fill="#171a21"/><circle cx="21" cy="12" r="4" fill="none" stroke="#c7d5e0" stroke-width="2"/><circle cx="12" cy="21" r="3" fill="#c7d5e0"/><path d="M13 20l6-6" stroke="#c7d5e0" stroke-width="2"/>')
    function dot(c) {
        return svg('<circle cx="16" cy="16" r="10" fill="' + c + '"/>');
    }

    function fake(id, icon) {
        return {
            id: id,
            title: id,
            tooltipTitle: "",
            icon: icon,
            status: Status.Active,
            hasMenu: true,
            onlyMenu: false,
            activate: () => {},
            secondaryActivate: () => {},
            scroll: () => {},
            display: () => {}
        };
    }
    readonly property var items: [fake("bitwarden", shieldIcon), fake("whatsapp", greenIcon), fake("teams", teamsIcon), fake("vpn", redBlueIcon), fake("check", checkIcon), fake("discord", chatIcon), fake("chrome", multiIcon), fake("nextcloud", cloudIcon), fake("display", lineIcon), fake("status", dot("#e01b24"))]
    readonly property var yours: [fake("signal", signalIcon), fake("element", elementIcon), fake("vesktop", vesktopIcon), fake("zapzap", greenIcon), fake("teams", teamsIcon), fake("bitwarden", shieldIcon), fake("nextcloud", cloudIcon), fake("steam", steamIcon)]
}
