.pragma library

// Where desktop widgets go. Pure: no Quickshell, no QML types, so a
// test can call it (tools/placement-test). Every rectangle is logical px in
// global layout coordinates ({x, y, w, h}).
//
// monitors: [{name, x, y, w, h, reserved: [left, top, right, bottom],
//             special: bool (a special workspace is open on it),
//             windows: [{x, y, w, h}] (windows on its current workspace)}]
// widgets:  [{id, group, home, spot, w, h, margin, follow, candidates, full, atX}]
//   group:      widgets of one group never share a monitor (one window per
//               screen per widget kind)
//   spot:       "top-left" | "top-right" | "bottom-left" | "bottom-right" | "center"
//   w, h:       the card; margin: its distance to the usable edge
//   follow:     "covered" | "busy" | "off"
//   candidates: monitor names to try after home; empty = every monitor left
//               to right
//   full, atX:  (optional) placed against the whole monitor, not the usable
//               area (the big clock); atX: the left as a share of its width
// previous:   the last result ({id: {monitor, spot}}), optional: a moved
//             widget stays where it is while that is free
// returns {id: {monitor, spot}}

var CORNERS = ["top-left", "top-right", "bottom-left", "bottom-right"];

function flipH(s) {
    return s.endsWith("left") ? s.replace("left", "right") : s.replace("right", "left");
}

function flipV(s) {
    return s.startsWith("top") ? s.replace("top", "bottom") : s.replace("bottom", "top");
}

// The other corners, nearest first: across, then up/down, then diagonal.
function otherCorners(spot) {
    if (CORNERS.indexOf(spot) < 0)
        return CORNERS.slice();
    return [flipH(spot), flipV(spot), flipV(flipH(spot))];
}

// The usable area: the monitor minus reserved space (the bar).
function usable(m) {
    var r = m.reserved || [0, 0, 0, 0];
    return {
        x: m.x + (r[0] || 0),
        y: m.y + (r[1] || 0),
        w: m.w - (r[0] || 0) - (r[2] || 0),
        h: m.h - (r[1] || 0) - (r[3] || 0)
    };
}

// The card's rectangle at `spot`, as the widget window puts it (anchored to
// the usable edges with `margin`, centered when no corner; `opts.full`: the
// whole monitor, `opts.atX`: the left at that share of its width).
function cardRect(m, spot, w, h, margin, opts) {
    var u = opts && opts.full ? {
        x: m.x,
        y: m.y,
        w: m.w,
        h: m.h
    } : usable(m);
    var x, y;
    if (spot.endsWith("left"))
        x = u.x + margin;
    else if (spot.endsWith("right"))
        x = u.x + u.w - margin - w;
    else
        x = opts && opts.atX !== undefined && opts.atX !== null ? u.x + Math.round(u.w * opts.atX) : u.x + (u.w - w) / 2;
    if (spot.startsWith("top"))
        y = u.y + margin;
    else if (spot.startsWith("bottom"))
        y = u.y + u.h - margin - h;
    else
        y = u.y + (u.h - h) / 2;
    return {
        x: x,
        y: y,
        w: w,
        h: h
    };
}

// The widget's area: the card plus its margin on every side.
function area(m, spot, wd) {
    var c = cardRect(m, spot, wd.w, wd.h, wd.margin, wd);
    return {
        x: c.x - wd.margin,
        y: c.y - wd.margin,
        w: c.w + 2 * wd.margin,
        h: c.h + 2 * wd.margin
    };
}

function overlaps(a, b) {
    return a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;
}

// Is `spot` on `m` hidden for this widget (by windows, not by widgets)?
function covered(m, spot, wd) {
    if (m.special)
        return true;
    var wins = m.windows || [];
    if (wd.follow === "busy")
        return wins.length > 0;
    var a = area(m, spot, wd);
    for (var i = 0; i < wins.length; i++) {
        if (overlaps(a, wins[i]))
            return true;
    }
    return false;
}

// Home first, then the candidates (or every monitor left to right), each
// once, connected only.
function order(wd, monitors) {
    var byName = {};
    monitors.forEach(function (m) {
        byName[m.name] = m;
    });
    var rest = (wd.candidates && wd.candidates.length > 0) ? wd.candidates.slice() : monitors.slice().sort(function (a, b) {
        return a.x - b.x || a.y - b.y;
    }).map(function (m) {
        return m.name;
    });
    var out = [];
    [wd.home].concat(rest).forEach(function (n) {
        if (byName[n] && out.indexOf(n) < 0)
            out.push(n);
    });
    return out.map(function (n) {
        return byName[n];
    });
}

function place(widgets, monitors, previous) {
    var result = {};
    var taken = {}; // "monitor|spot" -> true
    var groups = {}; // "monitor|group" -> true
    var byName = {};
    monitors.forEach(function (m) {
        byName[m.name] = m;
    });
    var list = widgets.slice().sort(function (a, b) {
        return a.id < b.id ? -1 : a.id > b.id ? 1 : 0;
    });

    function claim(wd, monitor, spot) {
        result[wd.id] = {
            monitor: monitor,
            spot: spot
        };
        taken[monitor + "|" + spot] = true;
        groups[monitor + "|" + wd.group] = true;
    }

    function free(wd, m, spot) {
        return !taken[m.name + "|" + spot] && !groups[m.name + "|" + wd.group] && !covered(m, spot, wd);
    }

    // Pass 1: widgets that stay home (follow off, or own spot free) claim it
    // first, so a mover never pushes a visible widget away.
    var movers = [];
    list.forEach(function (wd) {
        var home = byName[wd.home];
        if (wd.follow === "off" || !home)
            claim(wd, wd.home, wd.spot);
        else if (free(wd, home, wd.spot))
            claim(wd, wd.home, wd.spot);
        else
            movers.push(wd);
    });

    // Pass 2: a mover still free where it last was stays there (it moves
    // only when covered there, or home once home is free), and claims that
    // place before the others look, so one mover never pushes another.
    movers = movers.filter(function (wd) {
        var last = previous && previous[wd.id];
        var m = last && order(wd, monitors).find(function (o) {
            return o.name === last.monitor;
        });
        if (!m || (last.monitor === wd.home && last.spot === wd.spot) || !free(wd, m, last.spot))
            return true;
        claim(wd, last.monitor, last.spot);
        return false;
    });

    // Pass 3: same spot on the next monitors, then the other corners monitor
    // by monitor; none free: where it last was, else home.
    movers.forEach(function (wd) {
        var ms = order(wd, monitors);
        for (var i = 1; i < ms.length; i++) {
            if (free(wd, ms[i], wd.spot))
                return claim(wd, ms[i].name, wd.spot);
        }
        var others = otherCorners(wd.spot);
        for (var j = 0; j < ms.length; j++) {
            for (var k = 0; k < others.length; k++) {
                if (free(wd, ms[j], others[k]))
                    return claim(wd, ms[j].name, others[k]);
            }
        }
        // None free: stay at the last place, if that monitor is still
        // there and nobody took the spot meanwhile; else home.
        var last = previous && previous[wd.id];
        if (last && byName[last.monitor] && !taken[last.monitor + "|" + last.spot] && !groups[last.monitor + "|" + wd.group])
            return claim(wd, last.monitor, last.spot);
        result[wd.id] = {
            monitor: wd.home,
            spot: wd.spot
        };
    });
    return result;
}

// Between two `monitors` answers only windows moved: the same monitors and
// the same windows by size (a drag), so the caller waits longer to settle.
function onlyMoved(a, b) {
    function shape(ms) {
        return JSON.stringify([ms.map(function (m) {
                return [m.name, m.x, m.y, m.w, m.h, m.reserved, m.special];
            }), [].concat.apply([], ms.map(function (m) {
                return (m.windows || []).map(function (w) {
                    return w.w + "x" + w.h;
                });
            })).sort()]);
    }
    return JSON.stringify(a) !== JSON.stringify(b) && shape(a) === shape(b);
}
