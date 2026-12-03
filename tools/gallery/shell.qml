//@ pragma UseQApplication
import Quickshell
import Quickshell.Io
import QtQuick
import "shell/core"
import "shell/designs/minimal"
import "shell/modules/bar"
import "shell/modules/calendar"
import "shell/modules/weather"
import "pages"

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
ShellRoot {
    id: root

    readonly property string out: Quickshell.env("GALLERY_OUT") || "."
    readonly property string style: Quickshell.env("GALLERY_STYLE") || "filled"
    readonly property string font: Quickshell.env("GALLERY_FONT") || "rubik"
    readonly property bool cells: Quickshell.env("GALLERY_CELLS") === "1"
    readonly property var allPages: ["Blocks", "Bar", "AudioLooks", "AudioPopout", "Workspaces", "Tray", "TrayMenu", "TrayIcons", "TintAlpha", "Osd", "OsdDrawer", "Launcher", "LauncherPlaces", "LauncherPlaces2", "LauncherModes", "History", "HistoryStacks", "HistoryCaelestia", "Popups", "Notifications", "MediaWidget", "MediaCard", "MediaSwitch", "MediaLooks", "MediaSkeleton", "MediaSwitchers", "WeatherWidget", "WeatherLooks", "WeatherHours", "WallpaperSets", "RuntimeChoices", "Stats", "GameStrip", "ShareIndicator", "SharePrivacy", "PrivacyChips", "Lock", "LockCards", "LockError", "CalendarSizes", "CalendarViews", "CalendarViewsL", "CalendarLooks", "CalendarStates", "CalendarExpand", "CalendarExpandedWeek", "CalendarToggles", "CalendarLock", "CalendarMonthSplit", "CalendarMonthBars", "CalendarMonthHeat", "CalendarWeekM", "Dock", "DockColumn", "DockCards", "DockBar", "DockSeparate", "DockAgenda", "DockViews", "DockWidgets", "DockSharing", "CalendarSheet", "CalendarEdit", "CalendarQuickAdd", "CalendarEditor", "CalendarWeekDrag", "CalendarShared", "CalendarWindow", "CalendarWindowEdit", "CalendarWindowNew", "CalendarWindowMonth", "CalendarWindowAgenda", "CalendarWindowYear", "CalendarWindowSearch", "CalendarWindowShare", "CalendarAccounts", "MusicFloat", "MusicNarrow", "MusicStates", "MusicMediaExtras", "MusicPlayerError", "MusicSync", "MusicOffline", "MusicWindow", "MusicApp", "MusicNav", "MusicPanel", "MusicEdit", "MusicLyrics", "MusicLyricsStates", "MusicKeys", "MusicAutoplay", "MusicAlbum", "MusicSpokenLib", "MusicBookGroups", "MusicSpaces", "MusicPodcasts", "MusicSpokenPlay", "MusicSpokenSide", "MediaSpoken", "MusicAudiobooks", "MusicBookPages", "MusicNoCover", "MusicContinueMenu", "HomeBar", "HomePopout", "HomeLights", "HomeWidget", "HomeDock", "HomeOverview", "HomeOverviewWindow", "HomeDashboards", "HomeDashboardsWide", "HomeAccounts", "VaultSheets", "VaultPin", "VaultAccounts", "Passwords", "PasswordsEdit", "PasswordsSecurity", "PasswordsNew", "PasswordsSharing", "AutofillBubble", "SaveLogin", "SharePicker", "SharePickerMonitors", "SharePickerWindows", "SceneDesktop", "SceneLauncher", "SceneNotifications", "SceneLock", "SceneSharing", "SceneMusic", "SceneCalendar", "ScenePasswords", "SceneHome", "SceneBar", "SceneBarClose", "SceneLaunchers", "SceneWallpapers", "SceneHistory", "SceneShare", "SceneOsdClose", "SceneDockClose", "SceneShareClose", "SceneTrayClose", "SceneWidgets", "SceneFontInter", "SceneFontGeist", "SceneLockChips", "SceneCalendarWeek", "SceneCalendarDay", "SceneCalendarMonth", "SceneCalendarAgenda", "SceneCalendarYear", "SceneCalendarNoSidebar", "SceneCalendarSunday", "SceneCalendar24hClose", "SceneCalendar12hClose", "SceneHomePlaces", "SceneHomeChipClose", "SceneHomeGlyphClose", "SceneHomeWidgetClose", "SceneMusicLayouts", "SceneMusicPlaces", "SceneGaming", "SceneGameClose", "SceneCaptureClose", "SceneModes"]
    readonly property var pages: {
        const want = (Quickshell.env("GALLERY_PAGES") || "").split(",").filter(p => p !== "");
        return want.length > 0 ? want : allPages;
    }
    property int index: -1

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
        if (Daemon.state?.look?.style !== root.style) {
            Daemon.state = Fake.state(root.style, root.font);
            Weather.forecast = {
                hourly: Fake.weatherHourly,
                daily: Fake.weatherDaily
            };
        }
        // The calendar service (090): CalendarLink drops its state on every
        // failed connect too.
        if (CalendarLink.info === null) {
            CalendarLink.info = Fake.calendarInfo;
            CalendarLink.reply = {
                from: "2026-10-26",
                to: "2026-12-07",
                hidden: false,
                events: Fake.calendarEvents
            };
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

    function next() {
        index++;
        if (index >= pages.length) {
            console.log("GALLERY DONE");
            Qt.quit();
            return;
        }
        Cells.clear();
        loader.source = "pages/" + pages[index] + ".qml";
    }

    // One cell after another (grabToImage is asynchronous), then the next page.
    function grabCells(name: string, left: var) {
        if (left.length === 0) {
            next();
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
        Calendar.fixedNow = Fake.calendarNow;
        Clock.fixed = Fake.calendarNow;
        fakeState();
        Qt.callLater(next);
    }

    FloatingWindow {
        implicitWidth: 1600
        implicitHeight: 1200
        color: "transparent"

        Loader {
            id: loader
            onLoaded: {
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
                loader.item.grabToImage(r => {
                    r.saveToFile(path);
                    console.log("GALLERY WROTE " + path);
                    root.grabCells(name, root.cells ? Cells.items.slice() : []);
                });
            }
        }
    }
}
