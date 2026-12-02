import Quickshell
import QtQuick
import "streams.js" as S

// Tests for the player -> stream matching. Run with run.sh (it copies
// shell/modules/media/streams.js next to this file). Prints
// "STREAMS OK <n>" or "STREAMS FAIL ..." lines, then quits.
ShellRoot {
    Component.onCompleted: {
        let n = 0;
        let fails = 0;
        function eq(name, got, want) {
            n++;
            const g = JSON.stringify(got), w = JSON.stringify(want);
            if (g !== w) {
                fails++;
                console.log("STREAMS FAIL " + name + ": got " + g + " want " + w);
            }
        }
        function st(id, app, bin, extra) {
            return {
                id: id,
                name: (extra && extra.node) || app,
                props: Object.assign({
                    "application.name": app,
                    "application.process.binary": bin
                }, (extra && extra.props) || {})
            };
        }
        // As seen live: Zen's two tabs, vesktop, mpv.
        const zenYt = st(91, "Zen", "zen", {
            props: {
                "media.name": "Does Iron + Diamond = Steel? - YouTube"
            }
        });
        const zenOther = st(107, "Zen", "zen", {
            props: {
                "media.name": "Titan.DS"
            }
        });
        const vesktop = st(109, "vesktop", "electron", {
            props: {
                "application.icon-name": "vesktop"
            }
        });
        const mpv = st(120, "mpv", "mpv");
        const firefox = st(130, "Firefox", ".firefox-wrapped", {
            props: {
                "media.name": "Lofi radio"
            }
        });
        const all = [zenYt, zenOther, vesktop, mpv, firefox];

        const zen = {
            identity: "Mozilla zen",
            desktopEntry: "zen",
            dbusName: "org.mpris.MediaPlayer2.firefox.instance_1_96",
            trackTitle: "Does Iron + Diamond = Steel?"
        };
        eq("zen: its tab by title", S.match(zen, all), [91]);
        eq("zen: no title, all its tabs", S.match(Object.assign({}, zen, {
            trackTitle: ""
        }), all), [91, 107]);
        eq("zen: title in no tab, all", S.match(Object.assign({}, zen, {
            trackTitle: "Something else"
        }), all), [91, 107]);
        eq("zen: desktop entry before bus name (no firefox)", S.match(zen, [firefox, zenOther]), [107]);
        eq("zen: closed, bus name falls to firefox", S.match(zen, [firefox, vesktop]), [130]);
        const ff = {
            identity: "Mozilla Firefox",
            desktopEntry: "firefox",
            dbusName: "org.mpris.MediaPlayer2.firefox.instance_1_84",
            trackTitle: "Lofi radio"
        };
        eq("firefox: wrapped binary", S.match(ff, all), [130]);
        eq("own: mpv", S.match({
            identity: "Spectra",
            dbusName: "org.mpris.MediaPlayer2.spectra",
            own: true
        }, all), [120]);
        eq("own: a spectra-named stream first", S.match({
            identity: "Spectra",
            own: true
        }, all.concat([st(140, "spectra", "mpv")])), [140]);
        eq("mpv player", S.match({
            identity: "mpv",
            desktopEntry: "mpv",
            dbusName: "org.mpris.MediaPlayer2.mpv"
        }, all), [120]);
        eq("spotify: none", S.match({
            identity: "Spotify",
            desktopEntry: "spotify",
            dbusName: "org.mpris.MediaPlayer2.spotify"
        }, all), []);
        eq("spotify: found", S.match({
            identity: "Spotify",
            desktopEntry: "spotify",
            dbusName: "org.mpris.MediaPlayer2.spotify"
        }, [st(5, "spotify", "spotify")]), [5]);
        eq("flatpak id", S.match({
            identity: "Chromium",
            desktopEntry: "org.chromium.Chromium",
            dbusName: "org.mpris.MediaPlayer2.chromium.instance9"
        }, [st(6, "Chromium input", "chrome", {
                props: {
                    "pipewire.access.portal.app_id": "org.chromium.Chromium"
                }
            })]), [6]);
        eq("vlc by identity word", S.match({
            identity: "VLC media player",
            desktopEntry: "",
            dbusName: "org.mpris.MediaPlayer2.vlc"
        }, [st(7, "VLC media player (LibVLC 3.0.21)", "vlc")]), [7]);
        eq("no substring guess", S.match({
            identity: "Fire",
            dbusName: "org.mpris.MediaPlayer2.fire"
        }, all), []);
        eq("no player", S.match(null, all), []);
        eq("no streams", S.match(zen, []), []);
        eq("norm", [S.norm(".zen-beta-wrapped"), S.norm("zen-browser.desktop"), S.norm("Firefox")], ["zen", "zen", "firefox"]);

        eq("shown: loudest", S.shown([
            {
                volume: 0.3,
                muted: false
            },
            {
                volume: 0.8,
                muted: true
            }
        ]), {
            volume: 0.8,
            muted: false
        });
        eq("shown: all muted", S.shown([
            {
                volume: 0.3,
                muted: true
            },
            {
                volume: 0.8,
                muted: true
            }
        ]), {
            volume: 0.8,
            muted: true
        });
        eq("shown: none", S.shown([]), {
            volume: 0,
            muted: false
        });
        eq("step up", Math.round(S.stepped(0.5, 1) * 100), 55);
        eq("step down floor", S.stepped(0.02, -1), 0);
        eq("step up capped", S.stepped(0.98, 1), 1);
        eq("step up above 100 % stays", S.stepped(1.2, 1), 1.2);
        eq("step down above 100 %", Math.round(S.stepped(1.2, -1) * 100), 95);

        console.log(fails === 0 ? "STREAMS OK " + n : "STREAMS FAIL " + fails + " of " + n);
        Qt.exit(fails === 0 ? 0 : 1);
    }
}
