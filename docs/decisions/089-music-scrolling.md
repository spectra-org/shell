# 089 Music app: scrolling
Status: done · Source: you (2026-11-22: "fix scrolling. i noticed it all around the music app, scrolling through the ui takes ages and feels bad") + inferred

**Decision:** every scrolling view in the music app (pages, lists, grids, shelves, queue, lyrics, sheets) uses one shared wheel behaviour, `WheelScroll` in the minimal design's blocks:
- mouse wheel: 144 px per notch (three list rows), glided over 200 ms; quick notches add up, and a fast spin grows the step up to 3x (inferred);
- touchpad: follows the fingers 1:1, then glides on when they lift (a flick at their speed; inferred, Qt alone stops dead on Linux);
- drags and flicks: up to 4000 px/s, deceleration 3000 px/s² (Qt: 2500, 1500);
- sideways shelves (Home, Search) take only Shift + wheel; a plain wheel over them scrolls the page;
- the numbers are `Look.scroll` (step, ms, accel, maxVelocity, deceleration), not config keys (inferred).

**Why (measured, tools/music-scroll-test):** Qt Quick turns a wheel notch into a short flick: 72 px, and with its 15000 px/s² wheel deceleration and the 2500 px/s cap a fast spin of 10 notches moved only 420 px (Songs, Albums, Home alike). After: 144 px a notch, 2736 px for the same spin. Delegates were not the cause: a new screenful lays out in ~5 ms (Songs) and ~3 ms (Albums), no frame over 33 ms while scrolling, before and after.

**Flaws:** a real mouse and touchpad were not tried (the probe sends synthetic mouse notches only); if Qt on Wayland sends a touchpad without scroll phases it is stepped like a wheel. The acceleration may feel too eager on free-spinning wheels. Keyboard moves in a grid during a glide fight it for up to 200 ms. Tilt wheels over a shelf still use Qt's own short flick.

**Open:** a scroll bar (or a letter index) for Songs with thousands of rows; the step as a config key; the same behaviour in the shell's own lists (launcher, history, calendar) when wanted.
