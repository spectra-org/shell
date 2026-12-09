pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../modules/calendar"
import "../../modules/lock"
import "../../modules/media"
import "../../modules/weather"
import "calendar"
import "blocks"

// One lock entry by name: clock, date, password, and weather,
// calendar, media, notifications, battery as cards (or chips for
// weather and calendar with `[lock] widgets = "chips"`). An entry whose app
// is off, hidden by its privacy level or with nothing to show draws nothing
// and takes no room.
//   name:  the entry
//   large: the split layout's left side: the large clock, the date
//          in capitals, the wide password field
//   fakes: the gallery's stand-ins for what only a live session has
//          ({player, notifications, batteries}); null on a real lock
Loader {
    id: entry

    required property string name
    property bool large: false
    property var fakes: null
    readonly property string privacy: Lock.privacyOf(name)
    readonly property bool cards: Lock.widgets === "cards"

    visible: item !== null && !(item.empty ?? false)
    sourceComponent: {
        if (privacy === "hidden")
            return null;
        switch (name) {
        case "clock":
            return clockEntry;
        case "date":
            return dateEntry;
        case "password":
            return passwordEntry;
        case "weather":
            return !Weather.lockShown ? null : cards ? weatherCard : weatherChip;
        case "calendar":
            return !Calendar.lockShown ? null : cards ? calendarCard : calendarChip;
        case "media":
            return entry.fakes?.player || (Media.enabled && Media.active !== null) ? mediaCard : null;
        case "notifications":
            return entry.fakes?.notifications || Daemon.connected ? notifCard : null;
        case "battery":
            return batteryCard;
        default:
            return null;
        }
    }
    onLoaded: {
        if (item.privacy !== undefined)
            item.privacy = Qt.binding(() => entry.privacy);
        const f = entry.fakes;
        if (f?.player && name === "media")
            item.player = f.player;
        if (f?.notifications && name === "notifications") {
            item.items = f.notifications;
            item.since = 0;
        }
        if (f?.batteries && name === "battery")
            item.devices = f.batteries;
    }

    SystemClock {
        id: clock
        enabled: entry.name === "clock" || entry.name === "date"
        precision: SystemClock.Minutes
    }
    // The calendar's stopped clock when set (gallery only), else the wall clock.
    readonly property var now: Calendar.fixedNow ?? clock.date

    // Light clock, fixed-width digits (larger in the split layout).
    Component {
        id: clockEntry
        Label {
            role: entry.large ? "clockLarge" : "clock"
            tabular: true
            text: Qt.formatDateTime(entry.now, "hh:mm")
        }
    }

    Component {
        id: dateEntry
        Label {
            role: entry.large ? "title" : "input"
            tabular: true
            color: Theme.onSurfaceVariant
            font.capitalization: entry.large ? Font.AllUppercase : Font.MixedCase
            font.letterSpacing: entry.large ? Look.space.xs / 2 : 0
            text: entry.large ? Qt.formatDate(entry.now, "dddd · d MMMM") : Qt.formatDate(entry.now, "dddd, d MMMM yyyy")
        }
    }

    Component {
        id: passwordEntry
        LockPassword {
            fieldWidth: entry.large ? Look.lockFieldWidthLarge : Look.lockFieldWidth
        }
    }

    Component {
        id: weatherChip
        LockWeatherChip {}
    }
    Component {
        id: calendarChip
        CalendarLockEntry {}
    }
    Component {
        id: weatherCard
        LockWeatherCard {}
    }
    Component {
        id: calendarCard
        LockCalendarCard {}
    }
    Component {
        id: mediaCard
        LockMediaCard {}
    }
    Component {
        id: notifCard
        LockNotifCard {
            empty: count === 0
        }
    }
    Component {
        id: batteryCard
        LockBatteryCard {
            empty: shown.length === 0
        }
    }
}
