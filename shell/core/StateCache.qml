pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick

// The daemon's state cache: $XDG_STATE_HOME/spectra/state-cache.json, the
// state fields the desktop is drawn from (nothing private). Daemon shows it
// until the daemon answers and again while it is gone, so the first frame
// already has the wallpaper and the bar. Read once, blocking, at start; a
// missing, unreadable or other-version file counts as none. Data only.
Scope {
    id: root

    // The fields a state keeps while the daemon is away.
    readonly property var keys: ["wallpaper", "bar", "dock", "look", "theme", "roles", "media", "weather", "lock"]

    // {wallpaper, bar, ..., cached: true} from the file, or null.
    readonly property var data: {
        let v;
        try {
            v = JSON.parse(file.text() ?? "");
        } catch (e) {
            return null;
        }
        return v?.version === 1 ? pick(v) : null;
    }

    // Those fields of `state` (a live one), marked as cached.
    function pick(state) {
        const out = {
            cached: true
        };
        for (const k of keys) {
            if (state?.[k] !== undefined)
                out[k] = state[k];
        }
        return out;
    }

    FileView {
        id: file
        path: Paths.stateDir + "/state-cache.json"
        blockLoading: true
        printErrors: false
    }
}
