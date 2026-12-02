pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import "../../core"

// Weather state. Data only, no visuals. The daemon fetches and
// converts; this holds the current conditions (`state.weather`), the forecast
// (asked for on connect) and where the widget shows.
Singleton {
    id: root

    // Equal to WeatherInfo::default(), used without a daemon.
    readonly property var defaultInfo: ({
            enable: true,
            units: "metric",
            name: null,
            credit: null,
            current: null,
            stale: false,
            widget: {
                enable: true,
                monitor: "main",
                monitors: [],
                position: "top-right",
                size: 360,
                follow: "covered",
                follow_monitors: [],
                follow_targets: [],
                place: "float",
                dock: "panel",
                look: "tiles",
                hours: "curve"
            },
            hidden: false
        })
    readonly property var info: Daemon.state?.weather ?? defaultInfo
    // `[weather.widget] look` "tiles" (default) | "hero" | "minimal",
    // `hours` "curve" (default) | "columns" | "toggle".
    readonly property string look: ["hero", "tiles", "minimal"].includes(info.widget?.look) ? info.widget.look : "tiles"
    readonly property string hours: ["curve", "columns", "toggle"].includes(info.widget?.hours) ? info.widget.hours : "curve"

    readonly property var current: info.current ?? null
    // The last `weather` push (hourly and daily forecast).
    property var forecast: ({})
    readonly property var hourly: forecast.hourly ?? []
    readonly property var daily: forecast.daily ?? []
    readonly property string tempUnit: info.units === "imperial" ? "°F" : "°C"
    readonly property string windUnit: info.units === "imperial" ? "mph" : "km/h"

    // --- Forecast ----------------------------------------------------------

    function request() {
        Daemon.send({
            type: "weather"
        });
    }

    Component.onCompleted: {
        if (Daemon.connected)
            request();
    }

    Connections {
        target: Daemon

        function onMessage(msg) {
            if (msg.type === "weather")
                root.forecast = msg;
        }
        function onReset() {
            root.forecast = {};
        }
        function onHello() {
            root.request();
        }
    }

    // --- Where it shows ----------------------------------------------------

    // `hidden` (a mode) hides the widget and the bar entry, not the lock
    // entry.
    readonly property bool barShown: info.enable && !info.hidden && current !== null
    readonly property bool lockShown: info.enable && current !== null

    // Largest screen by area (first on a tie): the widget's monitor when the
    // daemon resolved none (or is down).
    readonly property string largestScreen: {
        let best = null;
        for (const s of Quickshell.screens) {
            if (best === null || s.width * s.height > best.width * best.height)
                best = s;
        }
        return best?.name ?? "";
    }

    function widgetOn(name) {
        const w = info.widget;
        if (!info.enable || !w.enable || info.hidden || current === null)
            return false;
        const list = w.monitors ?? [];
        return list.length > 0 ? list.includes(name) : name === largestScreen;
    }
}
