.pragma library

// The big clock's drift against burn-in (163): a figure-eight around the
// centre, one loop every PERIOD minutes, so it moves a few pixels a minute
// and never jumps. Pure: tools/drift-test calls it.

var PERIOD = 120;

// Where the clock is at `minutes` (any whole minute count, e.g. since the
// epoch): x and y in [-1, 1] of the drift range, (0, 0) the centre.
function offset(minutes) {
    var m = ((minutes % PERIOD) + PERIOD) % PERIOD;
    var a = 2 * Math.PI * m / PERIOD;
    return {
        x: Math.sin(a),
        y: Math.sin(2 * a)
    };
}

// The offset in px for a room of `w` x `h`, the range a fraction of it.
function pixels(minutes, w, h, range) {
    var o = offset(minutes);
    return {
        x: Math.round(o.x * w * range),
        y: Math.round(o.y * h * range)
    };
}
