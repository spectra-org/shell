import Quickshell
import QtQuick
import "../fzf.js" as Fzf
import "../modes.js" as Modes

// The launcher's apps: the installed ones (settled copies) and their
// ranking for a search. Data only.
Scope {
    id: root

    // Desktop ids not to list, and the launch counts by id.
    property var hidden: []
    property var counts: ({})

    // Installed, non-hidden apps. Counts for uninstalled apps are never seen.
    readonly property var appsLive: {
        const hidden = new Set(root.hidden);
        return DesktopEntries.applications.values.filter(e => !hidden.has(e.id));
    }
    // appsLive once it has settled: Quickshell rescans the desktop entries
    // now and then and rebuilds the list one entry at a time, which would
    // otherwise rebuild the results (and reset the launcher) many times.
    // The apps are plain copies (id, name, comment, genericName, icon): a
    // rescan deletes the desktop entry objects and makes new ones, and rows
    // holding the old ones would read null. launch() finds the live entry by
    // id. A rescan that changes nothing leaves `apps` as it is.
    property var apps: []
    property string appsKey: ""
    onAppsLiveChanged: settle.restart()

    Timer {
        id: settle
        interval: 200
        onTriggered: {
            const copies = root.appsLive.filter(e => e).map(e => ({
                        id: e.id,
                        name: e.name ?? "",
                        comment: e.comment ?? "",
                        genericName: e.genericName ?? "",
                        keywords: e.keywords ?? [],
                        icon: e.icon ?? ""
                    }));
            const key = JSON.stringify(copies);
            if (key !== root.appsKey) {
                root.appsKey = key;
                root.apps = copies;
            }
        }
    }

    function entry(id) {
        return DesktopEntries.applications.values.find(e => e && e.id === id) ?? null;
    }

    // Rebuilt only when the app list changes, not on every keystroke.
    readonly property var finder: new Fzf.Finder(apps, {
        selector: e => e.name ?? ""
    })

    // `more`: rows placed after the apps whose name matched (the extra ones).
    function rank(q, more) {
        const counts = root.counts;
        const count = e => counts[e.id] ?? 0;
        const name = e => e.name ?? "";
        if (q.trim() === "") {
            return apps.slice().sort((a, b) => count(b) - count(a) || name(a).localeCompare(name(b)));
        }
        // Plain matches before fuzzy ones: the name starts with the query,
        // then a word in it does, then it contains the query; letters merely
        // in order ("fir" in "Age of EmpIRes") come last.
        const needle = q.trim().toLowerCase();
        const tier = e => {
            const n = name(e).toLowerCase();
            if (n.startsWith(needle))
                return 0;
            if (n.split(/[^\p{L}\p{N}]+/u).some(w => w.startsWith(needle)))
                return 1;
            return n.includes(needle) ? 2 : 3;
        };
        const named = finder.find(q.trim()).map(r => ({
                    item: r.item,
                    score: r.score,
                    tier: tier(r.item)
                })).sort((a, b) => a.tier - b.tier || b.score - a.score || count(b.item) - count(a.item) || name(a.item).length - name(b.item).length || name(a.item).localeCompare(name(b.item))).map(r => r.item);
        // Apps whose name did not match come after every name match, ranked by
        // their keywords, generic name and comment (141).
        const hit = new Set(named.map(e => e.id));
        return named.concat(more ?? [], Modes.rankByText(apps.filter(e => !hit.has(e.id)), q, count));
    }
}
