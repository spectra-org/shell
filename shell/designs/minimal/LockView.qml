pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import QtQuick.Effects
import "../../core"
import "../../modules/lock"
import "../../modules/wallpaper"
import "blocks"

// Lockscreen content for one monitor. Opaque (an opaque base, Theme.scrim,
// under everything) except while `seeThrough`, which avoids a black start:
// at the start of a lock from the desktop the surface is transparent and
// the live desktop shows (session_lock_xray) while the backdrop fades in;
// during an unlock to the desktop the same backwards.
// The desktop snapshot (LockShots) is experimental (SPECTRA_LOCK_SNAPSHOT=1):
// with it on, a black start showed live.
// The motion is LockMotion; the layout LockSplitLayout. LockDebug logs
// the timing when asked.
Item {
    id: view

    required property string screenName
    property var screen: null
    // Same decode size and fill as the wallpaper layer (Background.qml), so the
    // image comes from Qt's pixmap cache at once instead of popping in.
    readonly property var imageSize: screen ? Qt.size(screen.width * (screen.devicePixelRatio ?? 1), screen.height * (screen.devicePixelRatio ?? 1)) : undefined
    readonly property var cfg: Lock.viewFor(screenName)
    readonly property bool input: Lock.showsInput(screenName)
    // Entry names to draw: `password` only on input monitors, appended there
    // when the config lacks it.
    readonly property var entries: Lock.entriesFor(screenName, input)

    // The surface (LockSurface, LockPreview) is transparent while this is
    // true; it starts true for a fresh lock from the desktop, so even the
    // first frame is transparent.
    property bool seeThrough: Lock.locked && !Lock.unlocking && Lock.animate && !Lock.atOnce && Lock.lockFrom === "desktop" && Date.now() - Lock.lockedAt < 1000
    // In its lock-in (Lock reports the lock only once no view is).
    readonly property bool lockingIn: waiting || motion.runningIn
    onLockingInChanged: Lock.settle.note()

    // The opaque base (scheme colours are opaque #rrggbb).
    readonly property color opaqueBase: Theme.scrim
    // Frames logged so far for this lock-in or unlock (LockDebug).
    property int logged: 0
    // The split layout's dashboard is out (it slides in with the lock-in).
    property bool dashOpen: true
    // The gallery's stand-ins for a live session (LockEntry.fakes).
    property var fakes: null
    // The layout (clock, date, field, dashboard) draws nothing until this
    // flips: from creation (frame 0) until the lock-in motion starts from
    // its start state, so no frame shows it at rest first.
    property bool contentShown: false

    // Lock-in start: it waits for this surface's own first frames (or
    // 1.5 s), not for lock(): the surfaces' first frame can come ~0.9 s after
    // lock().
    property bool waiting: false
    property bool frameSeen: false
    property int swaps: 0
    // For checks: the screen the start image is of, whether it shows, and
    // the backdrop.
    readonly property string shotName: desk.shotName
    readonly property bool shotShown: desk.ready && desk.visible
    readonly property real backdropOpacity: backdrop.opacity
    // How visible the content (clock, date, field) is, and its offset.
    readonly property real contentOpacity: layout.visible ? layout.opacity * mover.opacity : 0
    readonly property real contentY: mover.rise
    // How far the column travels: blur a short rise, push from well below.
    readonly property real riseBy: Lock.animationLook === "push" ? height * 0.3 : Look.lockRise
    // What LockMotion moves: the layout's group (placeholder until loaded).
    readonly property Item mover: layout.item?.mover ?? placeholder

    clip: true
    focus: true
    // Before the first frame. A session lock surface gets its own screen
    // only after it is complete (it reports the primary until then); a
    // snapshot follows the screen while waiting (onScreenNameChanged).
    Component.onCompleted: {
        forceActiveFocus();
        Lock.settle.add(view);
        dbg("view created (input " + input + ", seeThrough " + seeThrough + ", look " + Lock.animationLook + ")");
        if (!Lock.locked) {
            // Not a lock (the gallery): at rest.
            contentShown = true;
            return;
        }
        if (Lock.unlocking)
            startLockOut();
        else
            startLockIn(true);
    }
    Component.onDestruction: {
        Lock.settle.remove(view);
        dbg("view destroyed");
    }

    function dbg(what) {
        LockDebug.log(view.screenName, what);
    }

    // One line with what decides the colour of this frame.
    function dbgState(what) {
        if (!LockDebug.on)
            return;
        dbg(what + ": seeThrough " + seeThrough + ", base " + (seeThrough ? "hidden" : "shown") + ", window colour " + (view.Window.window?.color ?? "?") + ", desk " + (desk.url === "" ? "none" : (desk.ready ? "shown" : "loading")) + " blur " + desk.blur.toFixed(2) + " dim " + desk.dim.toFixed(2) + " scale " + desk.scale.toFixed(2) + ", backdrop " + backdrop.opacity.toFixed(2) + " (" + (backdropLoader.item?.ready ?? "?") + "), content " + mover.opacity.toFixed(2) + " rise " + mover.rise.toFixed(0));
    }

    // A snapshot belongs to its screen. A screen that changes while waiting
    // takes that screen's shot; one that changes later drops it, so a
    // monitor never shows another's desktop.
    // A surface can learn it is the input monitor after its lock-in began
    // (it started as a non-input one, content in place and fading with the
    // backdrop). The content then goes to its start at once (same event, so
    // no frame shows it at rest) and the lock-in plays on from there.
    // Its size (so the push's riseBy) can also come late.
    onInputChanged: contentFromStart()
    onRiseByChanged: {
        if (input)
            contentFromStart();
    }

    function contentFromStart() {
        if (waiting) {
            moverToStart();
        } else if (motion.runningIn) {
            dbg("screen or size known during the lock-in: content from its start");
            moverToStart();
            motion.playIn();
        }
    }

    onScreenNameChanged: {
        dbg("screen assigned");
        if (desk.shotName === screenName)
            return;
        if (waiting) {
            useShot(screenName);
            frameSeen = false;
            swaps = 0;
        } else if (desk.shotName !== "") {
            useShot("");
        }
    }

    // The snapshot of `name` ("" for none; none unless LockShots.wanted).
    function useShot(name) {
        desk.shotName = name;
        desk.isShot = true;
        desk.fallbackUrl = "";
        desk.url = name === "" ? "" : LockShots.urlFor(name);
        desk.useFallback();
        if (name !== "")
            dbg("snapshot: " + (desk.url === "" ? "none" : (desk.ready ? "ready " + desk.imageWidth + "x" + desk.imageHeight : "loading")));
    }

    function showFull() {
        motion.stop();
        startCap.stop();
        waiting = false;
        useShot("");
        backdrop.opacity = 1;
        mover.rise = 0;
        mover.opacity = 1;
        dashOpen = true;
        seeThrough = false;
        contentShown = true;
    }

    // `fresh`: a new lock, played from the desktop (or black). Otherwise (a
    // relock during the unlock) it goes on from the current values.
    function startLockIn(fresh) {
        // A fresh lock-in animates only within 1 s of lock(). Later (a monitor
        // reconnecting while locked, e.g. DisplayPort deep sleep) or with
        // lockedAt 0 (state back after a reload, or keepLocked) it shows at
        // once instead of fading in again. At once (a sleep is coming, the
        // session start): whole from the first frame.
        if (!Lock.animate || Lock.atOnce || (fresh && Date.now() - Lock.lockedAt >= 1000)) {
            dbg("lock-in: shown at once");
            showFull();
            return;
        }
        motion.stop();
        if (!fresh) {
            dbg("relock: lock-in from the current values");
            seeThrough = false;
            dashOpen = true;
            motion.playIn();
            return;
        }
        contentShown = false;
        const fromDesktop = Lock.lockFrom === "desktop";
        seeThrough = fromDesktop;
        desk.visible = true;
        desk.scale = 1;
        desk.radius = 0;
        desk.blur = 0;
        desk.dim = 0;
        backdrop.opacity = 0;
        moverToStart();
        dashOpen = false;
        frameSeen = false;
        swaps = 0;
        logged = 0;
        waiting = true;
        useShot(fromDesktop && LockShots.wanted ? view.screenName : "");
        dbgState("lock-in waits for the first frames");
        startCap.restart();
    }

    // Where the content starts a lock-in: on the input monitor riseBy below
    // its place and invisible (where the unlock leaves it); elsewhere in place.
    function moverToStart() {
        mover.rise = view.input ? riseBy : 0;
        mover.opacity = view.input ? 0 : 1;
    }

    function tryStart() {
        if (!waiting || !frameSeen)
            return;
        if (desk.url !== "" && !desk.ready && startCap.running)
            return;
        startCap.stop();
        logged = 0;
        // Again here: the surface learns its own screen (so `input`) and its
        // size (so the push's riseBy) only after it was created.
        moverToStart();
        contentShown = true;
        dbgState("lock-in motion starts");
        dashOpen = true;
        motion.playIn();
        // After the motion runs: `lockingIn` never drops in between.
        waiting = false;
    }

    function startLockOut() {
        waiting = false;
        startCap.stop();
        logged = 0;
        if (!Lock.animate) {
            dbg("unlock: at once");
            showFull();
            Lock.finishUnlock();
            return;
        }
        const toDesktop = Lock.unlockTo === "desktop";
        // With a snapshot the motion ends on it; without one the live
        // desktop shows through.
        desk.visible = toDesktop && desk.ready;
        seeThrough = toDesktop && !desk.ready;
        contentShown = true;
        dashOpen = false;
        dbgState("unlock motion starts");
        motion.playOut();
    }

    Item {
        id: placeholder
        property real rise: 0
    }

    LockMotion {
        id: motion
        desk: desk
        backdrop: backdrop
        column: view.mover
        look: Lock.animationLook
        riseBy: view.riseBy
        moves: view.input

        onInDone: {
            view.seeThrough = false;
            view.dbgState("lock-in motion done");
        }
        // Every monitor's view calls it; Lock.finishUnlock() is idempotent.
        // seeThrough stays on until the surface is gone, so no black frame.
        onOutDone: {
            view.dbgState("unlock motion done");
            Lock.finishUnlock();
        }
    }

    // The cap on waiting for the first frame (and a snapshot).
    Timer {
        id: startCap
        interval: 1500
        onTriggered: {
            view.dbg("first-frame wait capped at 1500 ms");
            view.frameSeen = true;
            view.tryStart();
        }
    }

    Connections {
        target: view.Window.window

        // Emitted once a frame is on screen. A snapshot is drawn a swap or
        // two after it is ready, so two swaps are awaited then.
        function onFrameSwapped() {
            if (view.logged < 5 && (view.waiting || motion.running)) {
                view.logged += 1;
                view.dbgState("frame swapped #" + view.logged);
            }
            if (!view.waiting || view.frameSeen)
                return;
            view.swaps += 1;
            if (desk.url !== "" && view.swaps < 2)
                return;
            view.frameSeen = true;
            view.tryStart();
        }
    }

    Connections {
        target: Lock

        // A view lives as long as its lock surface or preview window, so
        // these only matter while one is up (a relock, a surface kept by a
        // reload).
        function onLockedChanged() {
            if (Lock.locked && !Lock.unlocking)
                view.startLockIn(true);
            else if (!Lock.locked)
                view.showFull();
        }

        function onUnlockingChanged() {
            if (Lock.unlocking && Lock.locked)
                view.startLockOut();
        }

        function onRelocked() {
            view.startLockIn(false);
        }

        // A sleep comes during the lock-in: whole now, so the wake shows it so.
        function onAtOnceChanged() {
            if (Lock.atOnce && Lock.locked && !Lock.unlocking && view.lockingIn) {
                view.dbg("at once: the lock-in ends here");
                view.showFull();
            }
        }
    }

    Keys.onPressed: event => {
        const key = event.key;
        if (key === Qt.Key_Escape) {
            // In preview Esc always closes, even while PAM runs.
            if (Lock.preview !== "" && !Lock.keyringStep)
                Lock.unlock();
            else
                Lock.dismiss();
        } else if (key === Qt.Key_Return || key === Qt.Key_Enter) {
            Lock.submit();
        } else if (key === Qt.Key_Backspace) {
            // Ctrl+Backspace clears the whole password (no visible word boundaries).
            if (event.modifiers & Qt.ControlModifier)
                Lock.clear();
            else
                Lock.backspace();
        } else if (event.text.length > 0 && (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) === 0 && event.text.charCodeAt(0) >= 32 && event.text.charCodeAt(0) !== 127) {
            Lock.type(event.text);
        }
        event.accepted = true;
    }

    // Opaque base (Theme.scrim): under the fading backdrop and around the
    // pushed-back desktop. Hidden only while seeThrough.
    Rectangle {
        anchors.fill: parent
        visible: !view.seeThrough
        color: view.opaqueBase
    }

    // The desktop, under the backdrop.
    LockDesktop {
        id: desk
        onReadyChanged: view.dbg("snapshot " + (ready ? "ready " + imageWidth + "x" + imageHeight : "not ready"))
        anchors.fill: parent
        imageSize: view.imageSize
        wallFit: Wallpaper.forScreen(view.screenName).fit ?? "cover"
    }

    Item {
        id: backdrop
        anchors.fill: parent

        Loader {
            id: backdropLoader
            anchors.fill: parent
            sourceComponent: {
                const bg = view.cfg.background ?? "wallpaper";
                if (bg === "wallpaper")
                    return wallpaperBg;
                if (bg === "color")
                    return colorBg;
                return imageBg;
            }
        }

        // The dim over the background: the clock and the
        // field read on any wallpaper.
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(Theme.surfaceContainerLowest, Look.lockDim)
        }
    }

    Component {
        id: wallpaperBg

        Item {
            readonly property int blur: view.cfg.blur ?? 0
            readonly property bool ready: wallImage.status === Image.Ready

            Image {
                id: wallImage
                anchors.fill: parent
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
                cache: true
                onStatusChanged: view.dbg("backdrop wallpaper " + ["null", "ready", "loading", "error"][status] + ": " + source)
                sourceSize: view.imageSize
                source: Wallpaper.fileUrl(Wallpaper.forScreen(view.screenName).path)
                visible: false
            }

            MultiEffect {
                anchors.fill: parent
                source: wallImage
                autoPaddingEnabled: false
                blurEnabled: parent.blur > 0
                blurMax: 64
                blur: parent.blur / 64
            }
        }
    }

    Component {
        id: colorBg

        Rectangle {
            // Validated #RRGGBB (opaque) by the daemon.
            color: view.cfg.color ?? view.opaqueBase
        }
    }

    Component {
        id: imageBg

        Image {
            fillMode: Image.PreserveAspectCrop
            cache: true
            sourceSize: view.imageSize
            source: Wallpaper.fileUrl(view.cfg.background)
        }
    }

    // Off the input monitor the layout fades with the backdrop.
    Loader {
        id: layout
        anchors.fill: parent
        visible: view.contentShown
        opacity: view.input ? 1 : backdrop.opacity
        sourceComponent: splitLayout
        // A layout loaded while the lock-in waits starts where it would.
        onLoaded: {
            if (view.waiting)
                view.moverToStart();
        }
    }

    Component {
        id: splitLayout
        LockSplitLayout {
            entries: view.entries
            input: view.input
            dashOpen: view.dashOpen
            // At once: the drawer is out from the first frame; the unlock slides it.
            dashAnimated: !(Lock.atOnce && !Lock.unlocking)
            fakes: view.fakes
        }
    }
}
