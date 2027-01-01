pragma Singleton

import Quickshell
import QtQuick
import ".."

// The history drawer's fake notifications.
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

    // History: several apps, one critical entry, entries from
    // yesterday and older (local midnight based, so the sections show).
    readonly property real todaySec: {
        const d = new Date();
        return new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime() / 1000;
    }
    readonly property var history: [
        {
            id: 21,
            app: "System",
            summary: "Mouse battery at 5%",
            body: "G Pro turns off in about 10 minutes.",
            time: FakeNotifications.nowSec - 30,
            urgency: "critical",
            category: "device",
            desktop_entry: "",
            image: "",
            icon: "",
            actions: acts("default", "Open", "ok", "Got it")
        },
        {
            id: 20,
            app: "Vesktop",
            summary: "Alex",
            body: "Are we still on for tonight? I can bring the second controller.",
            time: FakeNotifications.nowSec - 120,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: "",
            icon: "",
            actions: acts("default", "Open")
        },
        {
            id: 19,
            app: "Signal",
            summary: "Mum",
            body: "Call me when you have a minute.",
            time: FakeNotifications.nowSec - 900,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "signal",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 18,
            app: "Vesktop",
            summary: "Sam",
            body: "Patch notes are out, the new map looks great.",
            time: FakeNotifications.nowSec - 1500,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 17,
            app: "Firefox",
            summary: "Download finished",
            body: "nixos-26.11.iso",
            time: FakeNotifications.nowSec - 2400,
            urgency: "low",
            category: "transfer.complete",
            desktop_entry: "firefox",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 31,
            app: "Zen",
            summary: "New message from Proton",
            body: "Your invoice for November is ready.",
            time: FakeNotifications.nowSec - 2700,
            urgency: "normal",
            category: "",
            desktop_entry: "zen",
            image: "/nonexistent/proton.png",
            icon: "",
            actions: []
        },
        {
            id: 30,
            app: "Zen",
            summary: "Pull request merged",
            body: "spectra #61: history looks",
            time: FakeNotifications.nowSec - 2800,
            urgency: "normal",
            category: "",
            desktop_entry: "zen",
            image: "/nonexistent/github.png",
            icon: "",
            actions: []
        },
        {
            id: 29,
            app: "Zen",
            summary: "Proton Mail",
            body: "2 new messages in Inbox",
            time: FakeNotifications.nowSec - 2900,
            urgency: "normal",
            category: "",
            desktop_entry: "zen",
            image: "/nonexistent/proton.png",
            icon: "",
            actions: []
        },
        {
            id: 16,
            app: "Nextcloud",
            summary: "All files synced",
            body: "12 files updated in Documents",
            time: FakeNotifications.nowSec - 3000,
            urgency: "normal",
            category: "",
            desktop_entry: "",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 15,
            app: "Vesktop",
            summary: "Alex",
            body: "Lobby is open whenever you are ready.",
            time: FakeNotifications.nowSec - 3300,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 25,
            app: "Vesktop",
            summary: "Sam",
            body: "gg",
            time: todaySec - 3600,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 24,
            app: "Vesktop",
            summary: "Alex",
            body: "Same time tomorrow?",
            time: todaySec - 2 * 3600,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 14,
            app: "Signal",
            summary: "Jo",
            body: "Thanks for the photos!",
            time: todaySec - 3 * 3600,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "signal",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 13,
            app: "System",
            summary: "Rebuild finished",
            body: "nixos-rebuild switch took 3 min",
            time: todaySec - 5 * 3600,
            urgency: "normal",
            category: "",
            desktop_entry: "",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 12,
            app: "Nextcloud",
            summary: "Sync paused",
            body: "The server could not be reached.",
            time: todaySec - 3 * 86400,
            urgency: "normal",
            category: "",
            desktop_entry: "",
            image: "",
            icon: "",
            actions: []
        }
    ]
}
