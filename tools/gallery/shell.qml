//@ pragma UseQApplication
import Quickshell
import Quickshell.Io
import QtQuick
import "shell/core"
import "shell/designs/minimal"
import "shell/modules/bar"
import "shell/modules/calendar"
import "shell/modules/cloudsync"
import "shell/modules/weather"
import "pages"
import "shell/contracts/fakes/all.js" as AllFakes

// Off-screen gallery (consistency pass, not shipped): renders each page in
// pages/ to <GALLERY_OUT>/<page>-<style>.png and quits. Run it through
// render.sh, which isolates it (QT_QPA_PLATFORM=offscreen, no Wayland,
// Hyprland, D-Bus, PipeWire or daemon), so nothing shows and nothing on the
// system is touched. Pages use fake data.
//   GALLERY_OUT:   output directory
//   GALLERY_STYLE: filled | outlined | flat (default filled)
//   GALLERY_FONT:  rubik | inter | geist (default rubik; a page may set its
//                  own with a `galleryFont` property)
//   GALLERY_PAGES: comma-separated page names (default: all)
//   GALLERY_CELLS: 1 also writes each labelled cell (Cells) of a page
//                  as <page>-<style>--<label slug>.png
// A page sets state, never behaviour: `galleryState` is laid over the fake
// daemon state (modes, sharing, stats, config) before the page is built, and
// the apps' services answer from it (FakeServices); `galleryStates`
// ({label: state}) builds the page once per label (Cells.variant names its
// cell). A render with sharing on fails if it draws a private fake text.
ShellRoot {
    id: root

    readonly property string out: Quickshell.env("GALLERY_OUT") || "."
    readonly property string style: Quickshell.env("GALLERY_STYLE") || "filled"
    readonly property string font: Quickshell.env("GALLERY_FONT") || "rubik"
    readonly property bool cells: Quickshell.env("GALLERY_CELLS") === "1"
    readonly property var allPages: ["Blocks", "Bar", "AudioLooks", "AudioPopout", "Workspaces", "WorkspacesActive", "Tray", "TrayMenu", "TrayIcons", "TintAlpha", "Osd", "OsdDrawer", "Launcher", "LauncherPlaces", "LauncherPlaces2", "LauncherModes", "History", "HistoryStacks", "HistoryCaelestia", "Popups", "PopupsReply", "HistoryReply", "Notifications", "MediaWidget", "MediaCard", "MediaSwitch", "MediaLooks", "MediaSkeleton", "MediaSwitchers", "WeatherWidget", "WeatherLooks", "WeatherHours", "WallpaperSets", "RuntimeChoices", "Stats", "GameStrip", "ShareIndicator", "SharePrivacy", "PrivacyChips", "Battery", "IdleDim", "LayoutPill", "DensityCompact", "DensityComfortable", "StatusPill", "WifiPopout", "BluetoothPopout", "OsdLaptop", "Lock", "LockCards", "LockError", "LockFingerprint", "FingerprintEnroll", "LockLaptop", "LockLaptopSmall", "CalendarSizes", "CalendarViews", "CalendarViewsL", "CalendarLooks", "CalendarStates", "CalendarExpand", "CalendarExpandedWeek", "CalendarToggles", "CalendarLock", "CalendarMonthSplit", "CalendarMonthBars", "CalendarMonthHeat", "CalendarWeekM", "Dock", "DockColumn", "DockCards", "DockBar", "DockSeparate", "DockAgenda", "DockAgendaM", "DockViews", "DockWidgets", "DockSharing", "DockRetract", "CalendarSheet", "CalendarEdit", "CalendarQuickAdd", "CalendarEditor", "CalendarWeekDrag", "CalendarShared", "CalendarWindow", "CalendarWindowEdit", "CalendarWindowNew", "CalendarWindowMonth", "CalendarWindowAgenda", "CalendarWindowAgendaOpen", "CalendarWindowSearch", "CalendarWindowShare", "CalendarWindowDay", "CalendarWindowDayNarrow", "CalendarWindowMonthNarrow", "CalendarWindowAgendaNarrow", "CalendarWindowNarrow", "CalendarWindowControls", "CalendarWindowControlsMax", "CalendarWindowControlsNarrow", "CalendarAgendaEnd", "CalendarAccounts", "MusicFloat", "MusicNarrow", "MusicStates", "MusicMediaExtras", "MusicPlayerError", "MusicSync", "MusicOffline", "MusicWindow", "MusicWindowControls", "MusicWindowMax", "MusicApp", "MusicNav", "MusicPanel", "MusicEdit", "MusicLyrics", "MusicLyricsStates", "MusicKeys", "MusicAutoplay", "MusicAlbum", "MusicSpokenLib", "MusicBookGroups", "MusicSpaces", "MusicPodcasts", "MusicSpokenPlay", "MusicSpokenSide", "MediaSpoken", "MusicAudiobooks", "MusicBookPages", "MusicNoCover", "MusicContinueMenu", "HomeBar", "HomePopout", "HomeLights", "HomeWidget", "HomeDock", "HomeOverview", "HomeOverviewWindow", "HomeWindowControls", "HomeDashboards", "HomeDashboardsWide", "HomeAccounts", "AppsNoAccount", "Welcome", "Settings", "Plugins", "PluginsQml", "PluginWindowControls", "PluginExamplesClose", "PluginExamplesPlaces", "ConnectBar", "ConnectBarMain", "BarLaptopEnd", "ConnectPopout", "ConnectMenuStates", "ConnectLock", "LockPower", "LockDevices", "ConnectLauncher", "Nextcloud", "VaultSheets", "VaultFingerprint", "VaultPin", "VaultAccounts", "Passwords", "PasswordsControls", "PasswordsEdit", "PasswordsSecurity", "PasswordsNew", "PasswordsSharing", "AutofillBubble", "SaveLogin", "Polkit", "PolkitSharing", "SharePicker", "SharePickerMonitors", "SharePickerWindows", "SceneDesktop", "SceneLauncher", "SceneNotifications", "SceneLock", "SceneSharing", "SceneMusic", "SceneCalendar", "ScenePasswords", "SceneHome", "SceneBar", "SceneBarClose", "SceneLaunchers", "SceneWallpapers", "SceneHistory", "SceneShare", "SceneOsdClose", "SceneDockClose", "SceneShareClose", "SceneTrayClose", "SceneWidgets", "SceneFontInter", "SceneFontGeist", "SceneLockChips", "SceneCalendarWeek", "SceneCalendarDay", "SceneCalendarMonth", "SceneCalendarAgenda", "SceneCalendarNoSidebar", "SceneCalendarSunday", "SceneCalendar24hClose", "SceneCalendar12hClose", "SceneHomePlaces", "SceneHomeChipClose", "SceneHomeGlyphClose", "SceneHomeWidgetClose", "SceneMusicLayouts", "SceneMusicPlaces", "SceneGaming", "SceneGameClose", "SceneCaptureClose", "SceneModes", "SceneBigClock", "BigClockLock", "BigClockLockNoField", "BigClockLockLaptop", "BigClockLockLaptopNoField"]
    readonly property var pages: {
        const want = (Quickshell.env("GALLERY_PAGES") || "").split(",").filter(p => p !== "");
        return want.length > 0 ? want : allPages;
    }
    property int index: -1
    // The page's states: labels, {label: state}, the one built now (-1: not
    // read yet) and the state laid over Fake.state.
    property var variants: []
    property var states: ({})
    property int variant: -1
    property var extra: ({})
    property string nextcloudKey: ""

    // The look (Look.style), the weather and the lock config come from the
    // daemon state. There is no daemon here: Daemon drops its state (and
    // its forecast) on every failed connect, so the fake ones are put back
    // each time. Gallery only.
    // GALLERY_THEME: a theme.json to render with (098: a generated light or
    // dark wallpaper scheme), e.g. from
    // cargo run -p spectra-theme --example scheme -- '#134262' tonalspot light
    readonly property var themeOverride: {
        if (!themeFile.loaded)
            return null;
        try {
            const t = JSON.parse(themeFile.text());
            return {
                scheme: t.scheme,
                colours: t.colours,
                mode: t.mode
            };
        } catch (e) {
            return null;
        }
    }
    FileView {
        id: themeFile
        path: Quickshell.env("GALLERY_THEME") || ""
        blockLoading: true
        property bool loaded: false
        onLoaded: loaded = true
    }
    onThemeOverrideChanged: fakeState()

    function fakeState() {
        ThemeFile.fake = Object.assign({
            style: root.style,
            font: loader.item?.galleryFont ?? root.font
        }, root.themeOverride ?? {});
        const key = root.style + "|" + JSON.stringify(root.extra);
        if (Daemon.state?._gallery !== key) {
            Daemon.state = Object.assign(Fake.state(root.style, root.font), root.extra, {
                _gallery: key
            });
            Weather.forecast = {
                hourly: FakeWeather.weatherHourly,
                daily: FakeWeather.weatherDaily
            };
        }
        // modes@1 as the daemon's node would say it for the state's modes.
        const on = Daemon.state?.modes ?? [];
        const modes = {
            modes: on.map(name => ({
                        name: name,
                        on: true,
                        setting: "auto",
                        switchable: name !== "locked",
                        reason: "its condition holds"
                    }))
        };
        if (JSON.stringify(Router.pinned["modes@1"]) !== JSON.stringify(modes))
            Router.pinned = Object.assign({}, Router.pinned, {
                "modes@1": modes
            });
        // The calendar service (090): CalendarLink drops its state on every
        // failed connect too; it answers for the mode (FakeServices).
        if (CalendarLink.info === null || (CalendarLink.info.private ?? "none") !== FakeServices.calendarPrivate || (CalendarLink.info.accounts ?? []).length !== FakeServices.calendarInfo().accounts.length) {
            CalendarLink.info = FakeServices.calendarInfo();
            CalendarLink.reply = FakeServices.calendarReply();
        }
        // The nextcloud service (174): drops its state on every failed connect too.
        const nc = JSON.stringify(Daemon.state?.nextcloud ?? null);
        if (root.nextcloudKey !== nc || (Nextcloud.info === null && nc !== "null")) {
            root.nextcloudKey = nc;
            Nextcloud.info = FakeServices.nextcloudInfo();
        }
    }

    Connections {
        target: Daemon
        function onStateChanged() {
            root.fakeState();
        }
    }
    Connections {
        target: CalendarLink
        function onInfoChanged() {
            root.fakeState();
        }
    }
    Connections {
        target: Nextcloud
        function onInfoChanged() {
            root.fakeState();
        }
    }

    function next() {
        index++;
        if (index >= pages.length) {
            console.log("GALLERY DONE");
            Qt.quit();
            return;
        }
        variants = [];
        states = {};
        variant = -1;
        extra = {};
        Cells.variant = "";
        Cells.clear();
        loader.source = "pages/" + pages[index] + ".qml";
    }

    // Builds the page again in its state number `i`.
    function build(i: int) {
        // The old page goes first (its deferred calls with it), then the
        // state, then the new page.
        loader.source = "";
        variant = i;
        extra = states[variants[i]];
        Cells.variant = variants[i];
        Cells.clear();
        fakeState();
        reload.restart();
    }
    Timer {
        id: first
        interval: 300
        onTriggered: root.build(0)
    }
    Timer {
        id: reload
        interval: 100
        onTriggered: loader.source = "pages/" + root.pages[root.index] + ".qml"
    }

    // After a page's grabs: its next state, else the next page.
    function done() {
        if (variant + 1 < variants.length)
            build(variant + 1);
        else
            next();
    }

    // One cell after another (grabToImage is asynchronous), then the next page.
    function grabCells(name: string, left: var) {
        if (left.length === 0) {
            done();
            return;
        }
        const c = left[0];
        const path = out + "/" + name + "-" + style + "--" + Cells.slug(c.label) + ".png";
        c.body.grabToImage(r => {
            r.saveToFile(path);
            console.log("GALLERY WROTE " + path);
            grabCells(name, left.slice(1));
        });
    }

    Component.onCompleted: {
        ContractFakes.scenarios = AllFakes.byContract;
        Calendar.fixedNow = FakeCalendar.calendarNow;
        Clock.fixed = FakeCalendar.calendarNow;
        Nextcloud.syncDelayMs = 0;
        fakeState();
        Qt.callLater(next);
    }

    // [look] density from the page's state, as Design.qml does.
    LookDensity {}

    // The page's frame as AppWindow says it (179 WC1: `galleryWindow`
    // {ownControls, frameless, maximized}); the window blocks read it.
    FloatingWindow {
        readonly property var frame: loader.item?.galleryWindow ?? null
        readonly property bool ownControls: frame?.ownControls ?? false
        readonly property bool frameless: frame?.frameless ?? false
        maximized: frame?.maximized ?? false
        implicitWidth: 1600
        implicitHeight: 1200
        color: "transparent"

        Loader {
            id: loader
            onLoaded: {
                if (root.variant < 0) {
                    const many = item.galleryStates ?? null;
                    const one = item.galleryState ?? null;
                    if (many !== null || one !== null) {
                        root.states = many ?? {
                            "": one
                        };
                        root.variants = Object.keys(root.states);
                        // Built once more in its state, once its own deferred calls ran.
                        first.restart();
                        return;
                    }
                    root.variant = 0;
                }
                root.fakeState();
                grab.restart();
            }
            onStatusChanged: {
                if (status === Loader.Error) {
                    console.warn("GALLERY FAIL " + root.pages[root.index]);
                    Qt.callLater(root.next);
                }
            }
        }

        // Fonts, images and animations settle before the grab.
        Timer {
            id: grab
            interval: 900
            onTriggered: {
                const name = root.pages[root.index];
                const path = root.out + "/" + name + "-" + root.style + ".png";
                if (FakeServices.sharing) {
                    const leaks = FakeServices.leaks(loader.item);
                    if (leaks.length > 0)
                        console.warn("GALLERY FAIL " + name + (Cells.variant ? " (" + Cells.variant + ")" : "") + " shows private text while sharing: " + leaks.join(", "));
                }
                loader.item.grabToImage(r => {
                    r.saveToFile(path);
                    console.log("GALLERY WROTE " + path);
                    root.grabCells(name, root.cells ? Cells.items.slice() : []);
                });
            }
        }
    }
}
