import Quickshell
import QtQuick
import Quickshell.Wayland
import "../../core"
import "../../modules/stats"
import "../../modules/sharing"
import "../../modules/notifications"
import "../../modules/launcher"
import "../../modules/bar"
import "../../modules/wallpaper"
import "../../modules/lock"
import "../../modules/idle"
import "../../modules/media"
import "../../modules/weather"
import "../../modules/clock"
import "../../modules/calendar"
import "../../modules/capture"
import "../../modules/compat"
import "../../modules/dock"
import "../../modules/music"
import "../../modules/home"
import "../../modules/fingerprint"
import "fingerprint"
import "music"
import "notifications"
import "game"
import "idle"
import "layouts"
import "sharing"
import "phone"

Item {
    // Lockscreen (038): a session lock, or overlay windows in preview (below).
    //
    // Reload safety: on a Quickshell reload the new WlSessionLock takes over
    // the old one's lock (matched by reloadableId; needs the LazyLoader in
    // shell.qml). If its `locked` were false at that moment it would release
    // the lock, and the Lock singleton's state only comes back after this
    // file's objects are reloaded. So `lockHold.held` is the lock target: it
    // is restored first (it MUST stay declared before the WlSessionLock) and
    // only follows Lock.locked once Lock is restored. Fail closed: if the
    // lock was held at the reload but Lock comes back unlocked (its state was
    // lost), Lock is put back to locked instead of the session being released.
    PersistentProperties {
        id: lockHold
        reloadableId: "spectraLockHold"

        property bool held: false
    }

    Connections {
        target: Lock

        function onRestoredChanged() {
            if (lockHold.held && !Lock.locked)
                Lock.keepLocked();
            lockHold.held = Lock.locked && Lock.preview === "";
            sessionLock.sync();
        }

        function onLockedChanged() {
            if (Lock.restored)
                lockHold.held = Lock.locked && Lock.preview === "";
        }
    }

    WlSessionLock {
        id: sessionLock
        reloadableId: "spectraSessionLock"

        locked: lockHold.held

        // `locked` reads the live state; `secure` is the compositor's
        // confirmation. Neither is re-emitted after a reload, so the state is
        // pushed again once Lock is restored.
        function sync() {
            Lock.confirmed = sessionLock.secure && sessionLock.locked;
            // The compositor ended (or refused) the lock while we want it.
            if (Lock.restored && !sessionLock.locked && Lock.locked && Lock.preview === "")
                Lock.lost();
        }

        // Deferred: on `finished` the manager emits secureStateChanged
        // before it drops its lock, so `locked` still reads true right then
        // (session_lock.cpp, SessionLockManager::unlock).
        onSecureChanged: {
            LockDebug.log("", "WlSessionLock secure = " + sessionLock.secure);
            Qt.callLater(sessionLock.sync);
        }
        onLockedChanged: {
            LockDebug.log("", "WlSessionLock locked = " + sessionLock.locked);
            Qt.callLater(sessionLock.sync);
        }

        surface: LockSurface {}
    }

    // A lock that fails at once (protocol missing, session already locked by
    // another client) emits nothing; check every 5 s until confirmed.
    Timer {
        interval: 5000
        repeat: true
        running: Lock.restored && Lock.locked && Lock.preview === "" && !Lock.confirmed
        onTriggered: sessionLock.sync()
    }

    // The theme from the daemon's state (the same message as
    // the wallpaper), and a wallpaper scheme starts on its picture's frame.
    Binding {
        target: ThemeFile
        property: "live"
        value: Daemon.state?.theme ? Object.assign({}, Daemon.state.theme, Daemon.state.look ?? {}) : null
    }
    Binding {
        target: Theme
        property: "waitForPictures"
        value: true
    }

    Variants {
        model: Quickshell.screens

        Background {
            required property var modelData
            screen: modelData
            wp: Wallpaper.forScreen(modelData.name)
        }
    }

    Variants {
        model: Quickshell.screens

        StatsPanel {
            required property var modelData
            screen: modelData
            wanted: Stats.active && Stats.place === "panel" && modelData.name === Stats.monitor
        }
    }

    // The game overlay as a HUD strip on the game's monitor (092 GO3).
    Variants {
        model: Quickshell.screens

        GameStrip {
            required property var modelData
            screen: modelData
            edge: Stats.stripEdge
            wanted: Stats.active && Stats.place === "strip" && modelData.name === Stats.gameMonitor
        }
    }

    Variants {
        model: Quickshell.screens

        // Share indicator (101): SI3's tab; SI1 and SI4 live in the bar.
        SharingTab {
            required property var modelData
            screen: modelData
            visible: Sharing.lookOn(modelData.name) === "tab"
        }
    }

    Variants {
        model: Quickshell.screens

        // SI2 (101, [sharing.indicator] frame).
        SharingFrame {
            required property var modelData
            screen: modelData
            target: modelData
        }
    }

    // [look] density and battery mode's calmer motion on Look (166); the dock pill (DK2) on the main monitor.
    LookDensity {}
    LookMotion {}
    LayoutToast {}

    // The idle dim (166 ID1) on every screen.
    Variants {
        model: Quickshell.screens

        DimOverlay {
            required property var modelData
            screen: modelData
        }
    }

    Variants {
        model: Quickshell.screens

        PopupStack {
            required property var modelData
            screen: modelData
            visible: Notifications.popups.length > 0
        }
    }

    Variants {
        model: Quickshell.screens

        HistoryPanel {
            required property var modelData
            screen: modelData
            wanted: Notifications.panelOpen && modelData.name === Notifications.panelScreen
        }
    }

    Variants {
        model: Quickshell.screens

        LauncherPanel {
            required property var modelData
            screen: modelData
            active: Launcher.open && modelData.name === Launcher.screenName
        }
    }

    Variants {
        model: Quickshell.screens

        Bar {
            required property var modelData
            screen: modelData
            cfg: BarConfig.forScreen(modelData.name)
            visible: cfg.enable
        }
    }

    // Preview windows (SPECTRA_LOCK_PREVIEW) exist only while a preview lock
    // is up, created fresh like the real lock surfaces: hidden persistent
    // ones rendered beside the real surfaces (046 Later), and a reshown one
    // drew a black first frame before its lock-in (093).
    LazyLoader {
        active: Lock.preview !== "" && Lock.locked

        Variants {
            model: Quickshell.screens

            LockPreview {
                required property var modelData
                screen: modelData
            }
        }
    }

    // Referencing the singleton instantiates it: idle reports (039).
    Component.onCompleted: {
        Idle.info;
        // The wallpaper picker's and the wallpaper set keys.
        LauncherWallpapers.active;
        WallpaperSets.tab;
        // Caelestia's globals (053), only while [compat] asks for them.
        CaelestiaShortcuts.active;
    }

    // OSD (041): pops up on a volume, mic or brightness change, and on
    // hovering its screen edge (054).
    Variants {
        model: Quickshell.screens

        Scope {
            id: osdScope
            required property var modelData

            OsdPanel {
                id: osdPanel
                screen: osdScope.modelData
                screenName: osdScope.modelData.name
            }
            OsdHoverStrip {
                screen: osdScope.modelData
                osd: osdPanel
                screenName: osdScope.modelData.name
            }
        }
    }

    // Media widget (042). Referencing Media here instantiates the singleton,
    // so the pause rule runs from design load.
    Variants {
        model: Quickshell.screens

        MediaWidget {
            required property var modelData
            screen: modelData
            available: Media.widgetOn(modelData.name) && !Dock.holds("media", modelData.name)
        }
    }

    // Capture (044): the area picker, open on every screen while a pick runs.
    // Referencing Capture outside the loader instantiates the singleton, so
    // the shortcuts work from design load.
    LazyLoader {
        active: Capture.pickerOpen

        Variants {
            model: Quickshell.screens

            AreaPicker {
                required property var modelData
                screen: modelData
            }
        }
    }

    // Weather widget (043). Referencing Weather here instantiates the
    // singleton, so the shortcut and the forecast request work from design load.
    Variants {
        model: Quickshell.screens

        WeatherWidget {
            required property var modelData
            screen: modelData
            available: Weather.widgetOn(modelData.name) && !Dock.holds("weather", modelData.name)
        }
    }

    // The big clock (163): the lock's clock on a monitor, under windows.
    Variants {
        model: Quickshell.screens

        BigClockWidget {
            required property var modelData
            screen: modelData
            available: BigClock.widgetOn(modelData.name)
        }
    }

    // Calendar widget (067). Referencing Calendar here instantiates the
    // singleton, so the range request (also for the lock entry) runs from
    // design load. The calendar is its own app (090): its data comes from
    // the calendar service; the widget's monitors are Spectra's (roles),
    // from the daemon's state.calendar.
    Binding {
        target: Calendar
        property: "hosted"
        value: Daemon.connected
    }
    Binding {
        target: Calendar
        property: "hostWidget"
        value: Daemon.state?.calendar?.widget ?? null
    }
    // The calendar window (103) is the calendar app's own process; the
    // shell has its global spectra:calendar and `qs ipc call calendar`,
    // which pass on to it while the calendar is on.
    Binding {
        target: CalendarApp
        property: "enabled"
        value: Daemon.state?.calendar?.enable === true || CalendarLink.connected
    }
    // The shell starts the service too when none answers (the daemon's
    // config says the calendar is on).
    Binding {
        target: CalendarLink
        property: "autoStart"
        value: Daemon.connected && Daemon.state?.calendar?.enable === true
    }
    Variants {
        model: Quickshell.screens

        CalendarWidget {
            required property var modelData
            screen: modelData
            available: Calendar.widgetOn(modelData.name) && !Dock.holds("calendar", modelData.name)
        }
    }

    // Home (088): the room's desktop widget, only while the home service
    // shows a room with `[home.widget] enable` (nothing is created when home
    // is unused). Docked, the dock column shows it instead.
    Variants {
        model: Quickshell.screens

        Scope {
            id: homeScope
            required property var modelData

            LazyLoader {
                active: Home.ok && (Home.widget.enable ?? false)
                HomeWidget {
                    screen: homeScope.modelData
                    available: Home.widgetOn(homeScope.modelData.name) && !Dock.holds("home", homeScope.modelData.name)
                }
            }
        }
    }

    // Home overview: where `[overview] place` puts it, on the
    // screen spectra:home (or the home popout's grid button) opened it on:
    // the big panel (default), the right-edge drawer, or one app window.
    // Nothing is created unless the home service shows a room.
    Variants {
        model: Quickshell.screens

        Scope {
            id: homeOverviewScope
            required property var modelData
            readonly property bool here: Home.overviewOpen && Home.overviewScreen === modelData.name

            LazyLoader {
                active: Home.available && Home.overviewPlace === "panel"
                HomePanel {
                    screen: homeOverviewScope.modelData
                    active: homeOverviewScope.here
                }
            }
            LazyLoader {
                active: Home.available && Home.overviewPlace === "drawer"
                HomeDrawer {
                    screen: homeOverviewScope.modelData
                    active: homeOverviewScope.here
                }
            }
        }
    }
    LazyLoader {
        active: Home.available && Home.overviewPlace === "window"
        HomeWindow {}
    }

    // Fingerprints (171): the window to add and remove fingers, made while
    // open. Referencing Fingerprint here makes its shortcut work from load.
    LazyLoader {
        active: Fingerprint.enable && Fingerprint.open
        FingerprintWindow {}
    }

    // Music (072): the library where `[music] place` puts it: float, drawer
    // or dock on the screen spectra:music opened it on, or a desktop widget
    // where it is on. "window" (the default) is its own process (082, 083:
    // spectra-org/music/shell/music-app.qml; Music passes the shortcut on to it).
    // Referencing Music here instantiates the singleton, so the shortcut
    // works from design load. The widget's monitors are Spectra's (roles):
    // from the daemon's state.music (083).
    Binding {
        target: Music
        property: "hostMonitors"
        value: Daemon.state?.music?.monitors ?? null
    }
    Variants {
        model: Quickshell.screens

        Scope {
            id: musicScope
            required property var modelData
            readonly property bool here: Music.openOn === modelData.name

            LazyLoader {
                active: Music.place === "float"
                MusicFloat {
                    screen: musicScope.modelData
                    active: musicScope.here
                }
            }
            LazyLoader {
                active: Music.place === "drawer"
                MusicDrawer {
                    screen: musicScope.modelData
                    active: musicScope.here
                }
            }
            LazyLoader {
                active: Music.place === "dock"
                MusicDock {
                    screen: musicScope.modelData
                    active: musicScope.here
                }
            }
            LazyLoader {
                active: Music.place === "widget"
                MusicWidget {
                    screen: musicScope.modelData
                    available: Music.widgetOn(musicScope.modelData.name)
                }
            }
        }
    }

    // Docked widgets (068): one dock window per screen edge that some
    // widget is set to dock on (created after the stats panel, so the
    // panel stays flush at the edge).
    Variants {
        model: Quickshell.screens

        Scope {
            id: dockScope
            required property var modelData

            LazyLoader {
                active: Dock.configured("left")
                WidgetDock {
                    screen: dockScope.modelData
                    edge: "left"
                }
            }
            LazyLoader {
                active: Dock.configured("right")
                WidgetDock {
                    screen: dockScope.modelData
                    edge: "right"
                }
            }
        }
    }

    // The vault (105): privacy and lock hooks, the SSH agent's question.
    VaultHost {}

    // The phone's launcher rows (170).
    PhoneLauncherLink {}
}
