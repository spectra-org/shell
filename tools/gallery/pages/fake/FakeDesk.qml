pragma Singleton

import Quickshell
import QtQuick

// Fake wallpapers and usage graphs.
Singleton {
    readonly property var wallpapers: [
        {
            path: "/nonexistent/forest.jpg",
            rel: "nature/forest.jpg"
        },
        {
            path: "/nonexistent/lake.jpg",
            rel: "nature/lake at dawn.jpg"
        },
        {
            path: "/nonexistent/city.jpg",
            rel: "city/night.jpg"
        },
        {
            path: "/nonexistent/space.jpg",
            rel: "space/nebula.png"
        },
        {
            path: "/nonexistent/abstract.jpg",
            rel: "abstract/waves.png"
        }
    ]

    function samples(base, amp, phase) {
        const out = [];
        for (let i = 0; i < 60; i++)
            out.push(Math.max(0, Math.min(100, base + amp * Math.sin(i / 5 + phase) + (i % 7) * 2)));
        return out;
    }
}
