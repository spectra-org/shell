pragma Singleton

import Quickshell
import QtQuick
import "../../core"
import "../../modules/weather"

// Display strings for weather values, shared by the widget, panel, bar and
// lock entries. A missing value (null, undefined) gives "".
Singleton {
    // The current conditions, shared by the widget and the panel.
    // Old data (shown in outline, with a "stale" note).
    readonly property bool stale: Weather.info.stale ?? false
    // "Feels like" temperature, "" when missing.
    readonly property string feelsLike: feelsLikeOf(Weather.current)
    // "Cloudy · H 11° L 3°"; either side may be missing.
    readonly property string summary: summaryOf(Weather.current)

    // The same for any current conditions (a panel or widget shown with
    // other data, e.g. the gallery).
    function feelsLikeOf(current) {
        return temp(current?.feels_like);
    }
    function summaryOf(current) {
        return [current?.condition ?? "", highLow(current?.high, current?.low)].filter(s => s !== "").join(" · ");
    }

    // 12°C
    function temp(v) {
        return typeof v === "number" ? Math.round(v) + Weather.tempUnit : "";
    }

    // Material Symbols glyph for a condition; clear has a night variant.
    function symbol(condition, isDay) {
        switch (condition) {
        case "clear":
            return isDay ? "clear_day" : "clear_night";
        case "cloudy":
            return "cloud";
        case "fog":
            return "foggy";
        case "rain":
            return "rainy";
        case "snow":
            return "cloudy_snowing";
        case "storm":
            return "thunderstorm";
        default:
            return "";
        }
    }

    // The condition's tone. `tint` washes the top of the card,
    // `glow` is the light where the glyph sits, `glyph` the glyph's colour.
    // Roles only (night: primary; sun: yellow/peach; rain: sky; storm:
    // tertiary; fog, snow, cloud: neutral).
    function toneOf(condition, isDay) {
        switch (condition) {
        case "clear":
            return isDay ? {
                tint: Theme.peach,
                glow: Theme.yellow,
                glyph: Theme.yellow
            } : {
                tint: Theme.primaryContainer,
                glow: Theme.primary,
                glyph: Theme.secondary
            };
        case "rain":
            return {
                tint: Theme.secondaryContainer,
                glow: Theme.sky,
                glyph: Theme.sky
            };
        case "storm":
            return {
                tint: Theme.tertiaryContainer,
                glow: Theme.tertiary,
                glyph: Theme.tertiary
            };
        case "snow":
            return {
                tint: Theme.surfaceContainerHighest,
                glow: Theme.onSurface,
                glyph: Theme.onSurface
            };
        case "fog":
            return {
                tint: Theme.surfaceContainerHighest,
                glow: Theme.onSurfaceVariant,
                glyph: Theme.onSurfaceVariant
            };
        default:
            return {
                tint: Theme.secondaryContainer,
                glow: Theme.secondary,
                glyph: Theme.secondary
            };
        }
    }

    // "Mon" for a day ("2026-11-03"), from its parts (as `day`).
    function weekday(date) {
        if (typeof date !== "string")
            return "";
        const p = date.split("-").map(Number);
        return p.length === 3 && !p.some(isNaN) ? Qt.formatDate(new Date(p[0], p[1] - 1, p[2]), "ddd") : date;
    }

    // "17:02" for the report time (unix seconds), "" when unknown.
    function updatedAt(current) {
        return typeof current?.updated === "number" ? Qt.formatTime(new Date(current.updated * 1000), "hh:mm") : "";
    }

    // "2 h old" / "40 min old" for stale data (the stale chip).
    function ageOf(current, nowMs) {
        if (typeof current?.updated !== "number")
            return "old";
        const min = Math.max(0, Math.round(((nowMs ?? Date.now()) / 1000 - current.updated) / 60));
        return min >= 90 ? Math.round(min / 60) + " h old" : min + " min old";
    }

    // Whether an hour ("2026-11-03T18:00") is between its day's sunrise and
    // sunset (night glyphs in the hours); true when unknown. All in the
    // provider's local time, compared as text.
    function isDayAt(time, daily) {
        if (typeof time !== "string")
            return true;
        const d = (daily ?? []).find(x => x.date === time.slice(0, 10));
        if (typeof d?.sunrise !== "string" || typeof d?.sunset !== "string")
            return true;
        return time >= d.sunrise && time < d.sunset;
    }

    // "14" for an hour ("2026-11-03T14:00").
    function hour(time) {
        return typeof time === "string" ? time.slice(11, 13) : "";
    }

    // The next `n` days after today.
    function nextDays(daily, n) {
        return (daily ?? []).slice(1, 1 + n);
    }

    // 12°
    function degrees(v) {
        return typeof v === "number" ? Math.round(v) + "°" : "";
    }

    // "2026-11-03T14:00" -> "14:00": the provider's local time, untouched.
    function clock(time) {
        return typeof time === "string" ? time.slice(11, 16) : "";
    }

    // "2026-11-03" -> "Tue 3". Built from its parts: new Date("2026-11-03")
    // would be UTC midnight, the day before in the Americas.
    function day(date) {
        if (typeof date !== "string")
            return "";
        const p = date.split("-").map(Number);
        if (p.length !== 3 || p.some(isNaN))
            return date;
        return Qt.formatDate(new Date(p[0], p[1] - 1, p[2]), "ddd d");
    }

    // "H 14° L 9°"; a missing side is left out.
    function highLow(high, low) {
        const parts = [];
        if (typeof high === "number")
            parts.push("H " + degrees(high));
        if (typeof low === "number")
            parts.push("L " + degrees(low));
        return parts.join(" ");
    }
}
