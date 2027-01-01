pragma Singleton

import Quickshell
import QtQuick
import ".."

// The fake notifications of the history stacks and caelestia pages.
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

    // History stacks and caelestia: the mockup's 19 notifications, with
    // avatars (Vesktop, Signal), a sent picture, a screenshot preview, a
    // critical battery, Spectra Music now playing, a calendar reminder,
    // Firefox per website (split_by_image in state()), Steam.
    readonly property string pics: Quickshell.shellDir + "/icons/pictures/"
    readonly property var history3: [
        {
            id: 119,
            app: "System",
            summary: "Mouse battery at 5%",
            body: "G Pro turns off in about 10 minutes.",
            time: FakeNotifications.nowSec - 20,
            urgency: "critical",
            category: "device",
            desktop_entry: "",
            image: "",
            icon: "",
            actions: acts("ok", "Got it")
        },
        {
            id: 118,
            app: "Spectra Music",
            summary: "Glass Harbour",
            body: "Night Pilots · Low Tide Choir",
            time: FakeNotifications.nowSec - 70,
            urgency: "low",
            category: "",
            desktop_entry: "spectra-music",
            image: Quickshell.shellDir + "/icons/covers/c3.png",
            icon: "",
            actions: []
        },
        {
            id: 117,
            app: "Vesktop",
            summary: "Alex",
            body: "Are we still on for tonight? I can bring the second controller. Lobby opens at 20:00, same server as last week.",
            time: FakeNotifications.nowSec - 120,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: pics + "avatar-A.png",
            icon: "",
            actions: acts("default", "Open", "reply", "Reply", "read", "Mark read")
        },
        {
            id: 116,
            app: "Vesktop",
            summary: "Mira",
            body: "sent a picture",
            time: FakeNotifications.nowSec - 180,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: pics + "sunset.png",
            icon: "",
            actions: acts("default", "Open")
        },
        {
            id: 115,
            app: "Screenshot",
            summary: "Screenshot saved",
            body: "Copied to the clipboard · 2560×1440",
            time: FakeNotifications.nowSec - 240,
            urgency: "normal",
            category: "transfer.complete",
            desktop_entry: "",
            image: pics + "screenshot.png",
            icon: "",
            actions: acts("default", "Open", "edit", "Edit", "folder", "Folder")
        },
        {
            id: 114,
            app: "Vesktop",
            summary: "Sam",
            body: "Patch notes are out, the new map looks great.",
            time: FakeNotifications.nowSec - 300,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: pics + "avatar-S.png",
            icon: "",
            actions: acts("default", "Open", "reply", "Reply", "read", "Mark read")
        },
        {
            id: 113,
            app: "Calendar",
            summary: "Dentist in 15 min",
            body: "15:30–16:00 · Mariahilfer Str. 88\nBring the insurance card.",
            time: FakeNotifications.nowSec - 720,
            urgency: "normal",
            category: "",
            desktop_entry: "",
            image: "",
            icon: "",
            actions: acts("snooze", "Snooze 10 min", "default", "Open")
        },
        {
            id: 112,
            app: "Vesktop",
            summary: "Alex",
            body: "Lobby is open whenever you are ready.",
            time: FakeNotifications.nowSec - 900,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: pics + "avatar-A.png",
            icon: "",
            actions: []
        },
        {
            id: 111,
            app: "Firefox",
            summary: "Pull request merged",
            body: "spectra #61: history looks",
            time: FakeNotifications.nowSec - 1500,
            urgency: "normal",
            category: "",
            desktop_entry: "firefox",
            image: Quickshell.shellDir + "/icons/covers/c1.png",
            icon: "",
            actions: acts("default", "Open")
        },
        {
            id: 110,
            app: "Firefox",
            summary: "Review requested",
            body: "spectra #64: special workspaces",
            time: FakeNotifications.nowSec - 1700,
            urgency: "normal",
            category: "",
            desktop_entry: "firefox",
            image: Quickshell.shellDir + "/icons/covers/c1.png",
            icon: "",
            actions: []
        },
        {
            id: 109,
            app: "Firefox",
            summary: "New message from Proton",
            body: "Your invoice for November is ready.",
            time: FakeNotifications.nowSec - 1900,
            urgency: "normal",
            category: "",
            desktop_entry: "firefox",
            image: Quickshell.shellDir + "/icons/covers/c6.png",
            icon: "",
            actions: []
        },
        {
            id: 108,
            app: "Steam",
            summary: "Jo is now playing",
            body: "Deep Rock Galactic",
            time: FakeNotifications.nowSec - 2400,
            urgency: "normal",
            category: "",
            desktop_entry: "steam",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 107,
            app: "Steam",
            summary: "Download complete",
            body: "Baldur's Gate 3 is ready to play",
            time: FakeNotifications.nowSec - 2700,
            urgency: "normal",
            category: "transfer.complete",
            desktop_entry: "steam",
            image: "",
            icon: "",
            actions: acts("default", "Play")
        },
        {
            id: 106,
            app: "Signal",
            summary: "Mum",
            body: "Call me when you have a minute.",
            time: FakeNotifications.nowSec - 3600,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "signal",
            image: pics + "avatar-K.png",
            icon: "",
            actions: acts("default", "Open")
        },
        {
            id: 105,
            app: "Signal",
            summary: "Jo",
            body: "Thanks for the photos!",
            time: FakeNotifications.nowSec - 4000,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "signal",
            image: pics + "avatar-J.png",
            icon: "",
            actions: []
        },
        {
            id: 104,
            app: "Firefox",
            summary: "Night Pilots uploaded",
            body: "Live at Harbour Hall (full set)",
            time: FakeNotifications.nowSec - 5200,
            urgency: "normal",
            category: "",
            desktop_entry: "firefox",
            image: Quickshell.shellDir + "/icons/covers/c4.png",
            icon: "",
            actions: []
        },
        {
            id: 103,
            app: "Nextcloud",
            summary: "All files synced",
            body: "12 files updated in Documents",
            time: FakeNotifications.nowSec - 7200,
            urgency: "low",
            category: "",
            desktop_entry: "",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 102,
            app: "Vesktop",
            summary: "Sam",
            body: "gg",
            time: FakeNotifications.nowSec - 9000,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: pics + "avatar-S.png",
            icon: "",
            actions: []
        },
        {
            id: 101,
            app: "Vesktop",
            summary: "Jo",
            body: "gg, same time tomorrow?",
            time: FakeHistory.todaySec - 2 * 3600,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: pics + "avatar-J.png",
            icon: "",
            actions: []
        }
    ]
}
