pragma Singleton

import Quickshell
import QtQuick
import ".."

// Fake notifications (protocol shapes, docs/protocol.md): the popups' and a
// phone message with an inline reply.
Singleton {
    // A notification's actions from key, label pairs.
    function acts(...pairs) {
        const out = [];
        for (let i = 0; i < pairs.length; i += 2)
            out.push({
                key: pairs[i],
                label: pairs[i + 1]
            });
        return out;
    }

    readonly property real nowSec: Date.now() / 1000

    readonly property var notifications: [
        {
            id: 1,
            app: "Vesktop",
            summary: "Alex",
            body: "Are we still on for tonight? I can bring the second controller.",
            time: nowSec - 60,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: "",
            icon: "",
            actions: acts("default", "Open", "reply", "Reply", "read", "Mark read")
        },
        {
            id: 2,
            app: "System",
            summary: "Mouse battery at 5%",
            body: "G Pro turns off in about 10 minutes.",
            time: nowSec - 5,
            urgency: "critical",
            category: "device",
            desktop_entry: "",
            image: "",
            icon: "",
            actions: acts("ok", "Got it")
        },
        {
            id: 3,
            app: "Firefox",
            summary: "Download finished",
            body: "spectra-0.4.tar.gz (12 MB) was saved to Downloads.",
            time: nowSec - 1800,
            urgency: "low",
            category: "transfer.complete",
            desktop_entry: "firefox",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 4,
            app: "Calendar",
            summary: "Stand-up in 10 minutes",
            body: "Daily sync · Room 3 and online. A longer body that wraps onto more lines so the line limit and the spacing between lines can be checked at a glance.",
            time: nowSec - 7200,
            urgency: "normal",
            category: "",
            desktop_entry: "org.gnome.Calendar",
            image: "",
            icon: "",
            actions: acts("join", "Join")
        }
    ]

    // A phone message from KDE Connect that takes an inline reply (PN3):
    // the "inline-reply" action and the placeholder hint, as kdeconnectd
    // sends them through KNotifications.
    readonly property var phoneMessage: ({
            id: 140,
            app: "KDE Connect",
            summary: "Mara Lindqvist",
            body: "Are we still on for Friday? I can bring the board game if you want",
            time: nowSec - 30,
            urgency: "normal",
            category: "",
            desktop_entry: "org.kde.kdeconnect.daemon",
            image: FakeStacks.pics + "avatar-M.png",
            icon: "",
            reply_placeholder: "Reply to Mara Lindqvist…",
            actions: acts("read", "Mark as read", "inline-reply", "Reply")
        })
}
